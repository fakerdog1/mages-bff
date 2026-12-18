"""Select products from independent release tags and build isolated release snapshots."""
import hashlib
import json
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / ".release"
PRODUCTS = json.loads((ROOT / "releases/products.json").read_text())
NOTES = json.loads((ROOT / "releases/notes.json").read_text())
VERSION = r"(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)(?:-(?:alpha|beta)\.[1-9]\d*)?"


def run(*cmd, cwd=ROOT, **kwargs):
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, **kwargs)
    if r.returncode:
        raise RuntimeError(f"{cmd[0]} {cmd[1]} failed\n{r.stdout[-700:]}\n{r.stderr[-800:]}")
    return r.stdout.strip()


def git(*args):
    return run("git", *args)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def files(root):
    return sorted(p for p in root.rglob("*") if p.is_file())


def hashes(root):
    return {p.relative_to(root).as_posix(): digest(p.read_bytes()) for p in files(root)}


def version_key(v):
    if not re.fullmatch(VERSION, v):
        raise ValueError(f"Unsupported version {v}")
    base, _, suffix = v.partition("-")
    label, _, count = suffix.partition(".")
    return (*map(int, base.split(".")), {"alpha": 0, "beta": 1, "": 2}[label], int(count or 0))


def next_version(previous, declared):
    if not previous or version_key(declared) > version_key(previous):
        return declared
    prefix, _, n = previous.rpartition(".")
    return f"{prefix}.{int(n) + 1}"


def metadata(path):
    return dict(re.findall(r"^## ([\w-]+):[ \t]*(.+)$", path.read_text(), re.M))


def last_release(key, product):
    prior = product.get("baseline")
    prefix = f"bff/{key}/v"
    for tag in git("tag", "--list", prefix + "*").splitlines():
        v = tag[len(prefix):]
        if not prior or version_key(v) > version_key(prior[0]):
            prior = [v, tag]
    return prior or (None, None)


def inputs(product):
    paths = [*product["folders"], "LICENSE"]
    if "BFF" in paths:
        paths.append("CREDITS.md")
    if "builder" in product:
        paths.extend([product["builder"], str(Path(product["toc"]).parent)])
    return paths


def changes(paths, ref):
    if ref:
        git("merge-base", "--is-ancestor", ref, "HEAD")
        changed = git("diff", "--name-only", "--no-renames", ref, "--", *paths).splitlines()
    else:
        changed = git("ls-files", "--", *paths).splitlines()
    extra = git("ls-files", "--others", "--exclude-standard", "--", *paths).splitlines()
    return sorted(set(changed + extra))


def plan(only=()):
    result, ids = {}, set()
    for key, product in PRODUCTS.items():
        fields = metadata(ROOT / product["toc"])
        targets = {}
        for service, field, pattern in [("curseforge", "X-Curse-Project-ID", r"[1-9]\d*"),
                                        ("wago", "X-Wago-ID", r"[A-Za-z0-9]+")]:
            value = fields.get(field) or product.get("stores", {}).get(service)
            if value:
                if not re.fullmatch(pattern, value) or (service, value) in ids:
                    raise ValueError(f"Invalid or duplicate {service} project ID for {key}")
                ids.add((service, value))
                targets[service] = value
        old, ref = last_release(key, product)
        paths = inputs(product)
        changed = changes(paths, ref)
        if not changed or (only and key not in only):
            continue
        version = next_version(old, fields["Version"])
        version_key(version)
        notes = NOTES.get(f"{key}/{version}")
        if not notes:
            notes = git("log", "--no-merges", "--format=%s", f"{ref}..HEAD", "--", *paths).splitlines() if ref else []
            if not notes or changes(paths, "HEAD"):
                areas = sorted({Path(f).parts[0] for f in changed})
                notes.append("Updated " + ", ".join(areas) + "." if ref else f"First release of {product['name']}.")
        result[key] = dict(name=product["name"], previous=old, version=version, channel=product["channel"],
                           tag=f"bff/{key}/v{version}", archive=f"{product['slug']}-{version}.zip",
                           stores=targets, changed=changed, notes=notes)
    return result


# Scan the whole proposed source tree, including tests and scripts pushed alongside
# releases. Report only file names so the values never appear in build logs.
PRIVATE_PATH = re.compile(rb"(?i)(?:[a-z]:/+users/|/(?:home|users)/[^/\s]+/|/mnt/[a-z]/|wtf/+account/|\b[0-9]{6,}#[0-9]+\b)")


def check_private_paths():
    for name in git("ls-files", "-z", "--cached", "--others", "--exclude-standard").split("\0"):
        path = ROOT / name
        if not path.is_file() or path.is_symlink():
            continue
        data = path.read_bytes()
        if b"\0" not in data and PRIVATE_PATH.search(data.replace(b"\\", b"/")):
            raise ValueError(f"Possible personal path or WoW account identifier in {name}")


def snapshot(dest):
    # Never copy .git, local credentials, past downloads or arbitrary untracked files.
    roots = ["site", "site-tools", "tests", "editions", "LICENSE", "CREDITS.md"]
    roots.extend(folder for p in PRODUCTS.values() for folder in p["folders"])
    for name in git("ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", *roots).split("\0"):
        src = ROOT / name
        if not src.is_file():
            continue
        if src.is_symlink() or not src.resolve().is_relative_to(ROOT) or any(x.startswith(".") for x in Path(name).parts):
            raise ValueError(f"Unexpected release input {name}")
        target = dest / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, target)


def members(root, product):
    for folder in product["folders"]:
        toc = root / folder / (folder + ".toc")
        yield toc
        xml = toc.with_name("Bindings.xml")
        if xml.exists():
            yield xml
        for line in toc.read_text().splitlines():
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            path = Path(line.replace("\\", "/"))
            if path.is_absolute() or ".." in path.parts or path.suffix not in (".lua", ".xml"):
                raise ValueError(f"Unexpected manifest entry {line}")
            yield toc.parent / path


def package(root, key, dest):
    product = PRODUCTS[key]
    if "builder" in product:
        run(sys.executable, product["builder"], dest, cwd=root)
        folders = [Path(product["toc"]).stem]
    else:
        folders = product["folders"]
        content = [(f.relative_to(root).as_posix(), f) for f in members(root, product)]
        for doc in ["LICENSE", "CREDITS.md"]:
            if doc in inputs(product):
                content.append((folders[0] + "/" + doc, root / doc))
        with zipfile.ZipFile(dest, "w") as archive:
            for name, file in sorted(content):
                entry = zipfile.ZipInfo(name)
                entry.external_attr = 0o100644 << 16
                archive.writestr(entry, file.read_bytes(), compress_type=zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(dest) as z:
        names = z.namelist()
        if z.testzip() or len(set(n.lower() for n in names)) != len(names):
            raise ValueError(f"Invalid archive {dest.name}")
        if {n.split("/")[0] for n in names} != set(folders):
            raise ValueError(f"Wrong folders in {dest.name}")
        for folder in folders:
            toc = z.read(f"{folder}/{folder}.toc").decode()
            for line in toc.splitlines():
                if line.strip() and not line.startswith("#"):
                    z.getinfo(folder + "/" + line.strip().replace("\\", "/"))
        for name in names:
            if name.endswith(".xml"):
                ElementTree.fromstring(z.read(name))


def stamp(root, selected):
    # The shared API version in NS.lua stays independent from the product versions.
    core = {p: v for p, v in hashes(root / "BFF").items() if p.endswith(".lua") and p != "UI/News.lua"}
    revision = digest(json.dumps(core, sort_keys=True).encode())[:12]
    for key, info in selected.items():
        product = PRODUCTS[key]
        if info["channel"] not in ("alpha", "beta", "stable"):
            raise ValueError(f"Unknown channel for {key}")
        toc = root / product["toc"]
        text = re.sub(r"^## Version: .+$", "## Version: " + info["version"], toc.read_text(), flags=re.M)
        if "BFF" in product["folders"]:
            info["core"] = revision
            text = text.replace("## Version:", f"## X-BFF-Core: {revision}\n## Version:")
        for store, field in (("curseforge", "X-Curse-Project-ID"), ("wago", "X-Wago-ID")):
            if store in info["stores"] and field not in metadata(toc):
                text = text.replace("## Version:", f"## {field}: {info['stores'][store]}\n## Version:")
        toc.write_text(text)


def test(root, selected):
    suites = ["shopper", "enchantbook"]
    if set(selected) != {"shopper"}:
        suites.extend(["smoke", "professions", "customers", "magebar", "magesupply", "radar", "sourcing", "shell"])
    for name in suites:
        for locale in ("enUS", "frFR"):
            out = run("lua5.1", f"tests/{name}.lua", locale, cwd=root)
            print(out.splitlines()[-1], flush=True)
    if set(selected) != {"shopper"}:
        for name in ("audit", "run", "enchanting", "public", "same", "marks"):
            print(run("lua5.1", f"tests/{name}.lua", cwd=root).splitlines()[-1], flush=True)
    print(run(sys.executable, "tests/editions.py", cwd=root))


def website(root, versions):
    # Stamp each download link and its visible label together. Different products
    # can share a version number and the source TOCs may already have been bumped.
    def stamp_download(match):
        for key, product in PRODUCTS.items():
            if match["slug"] == product["slug"]:
                return match[0].replace(match["version"], versions[key])
        raise ValueError(f"Unknown download {match['slug']}")

    download = re.compile(r'<a [^>]*href="(?:\.\./)?downloads/(?P<slug>[\w-]+?)-(?P<version>' +
                          VERSION + r')\.zip"[^>]*>.*?</a>', re.S)
    # Update the surrounding guide copy separately from the product links.
    suite = metadata(ROOT / PRODUCTS["mage"]["toc"])["Version"]
    buyer = metadata(ROOT / PRODUCTS["shopper"]["toc"])["Version"]
    for path in [*root.glob("site/**/*.html"), *root.glob("site-tools/gen_*.py"), root / "site-tools/features_foot.html"]:
        text = path.read_text()
        parts = []
        start = 0
        for match in download.finditer(text):
            parts.extend([text[start:match.start()], stamp_download(match)])
            start = match.end()
        parts.append(text[start:])
        for i in range(0, len(parts), 2):
            parts[i] = parts[i].replace("Shopper's BFF " + buyer, "Shopper's BFF " + versions["shopper"])
            parts[i] = parts[i].replace(suite, versions["mage"])
        path.write_text("".join(parts))
    shopper = root / PRODUCTS["shopper"]["toc"]
    shopper.write_text(re.sub(r"^## Version: .+$", "## Version: " + versions["shopper"], shopper.read_text(), flags=re.M))
    guide = root / "site-tools/dump_guide.lua"
    guide.write_text(guide.read_text().replace("version = BFF.VERSION", "version = " + json.dumps(versions["mage"])))
    for generator in ("gen_features", "gen_features_fr", "gen_ai", "ads"):
        run(sys.executable, f"site-tools/{generator}.py", cwd=root)
    for lang in ("", "fr"):
        page = root / "site" / lang / "index.html"
        text = page.read_text()
        picker = text.partition('<div class="download-options">')[2].partition('</details>')[0]
        for key, version in versions.items():
            if version and f"downloads/{PRODUCTS[key]['slug']}-{version}.zip" not in picker:
                raise ValueError(f"Missing {key} download in {page}")
