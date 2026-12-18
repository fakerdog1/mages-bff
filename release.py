#!/usr/bin/env python3
"""Build a reviewable release, then publish exactly that build by ID."""
import argparse
import fcntl
import json
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

from releases import build, publish
from releases.build import OUT, PRODUCTS, ROOT, digest, git, hashes, run


def explain(products):
    for key, p in PRODUCTS.items():
        if key not in products:
            print(key, "skipped")
            continue
        row = products[key]
        print(f"{row['name']} {row['previous'] or 'new'} -> {row['version']} ({len(row['changed'])} files)")
        print("  GitHub, website" + "".join(f", {k} {v}" for k, v in row["stores"].items()))
        for note in row["notes"]:
            print("  -", note)


def recovery(site):
    # Recover only a site already committed on main. Verify every previously built
    # archive against its original tracked sources before offering to deploy it.
    for name in git("ls-tree", "-r", "--name-only", "HEAD", "site").splitlines():
        target = site.parent / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(subprocess.check_output(["git", "show", "HEAD:" + name], cwd=ROOT))
    for key, p in PRODUCTS.items():
        version, ref = build.last_release(key, p)
        if not version:
            continue
        if ref != p.get("baseline", [None, None])[1]:
            raise RuntimeError("Resume the tagged release by its build ID instead of restoring the legacy site.")
        archive = ROOT / "site/downloads" / (p["slug"] + "-" + version + ".zip")
        folders = p["folders"]
        expected = set(git("ls-tree", "-r", "--name-only", ref, "--", *folders).splitlines())
        expected.add(folders[0] + "/LICENSE")
        if "BFF" in folders:
            expected.add("BFF/CREDITS.md")
        with zipfile.ZipFile(archive) as z:
            if len(z.namelist()) != len(expected) or set(z.namelist()) != expected:
                raise RuntimeError(f"Wrong package contents in {archive.name}")
            for name in expected:
                source = Path(name).name if name.endswith(("/LICENSE", "/CREDITS.md")) else name
                if z.read(name) != subprocess.check_output(["git", "show", ref + ":" + source], cwd=ROOT):
                    raise RuntimeError(f"{archive.name} differs from {ref} in {name}")
        shutil.copyfile(archive, site / "downloads" / archive.name)


def prepare(products, site_only=False):
    if not products and not site_only:
        print("No selected addon changes.")
        return
    head = git("rev-parse", "HEAD")
    dirty = bool(git("status", "--porcelain")) and not site_only
    OUT.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        work = Path(tmp) / "work"
        folder = Path(tmp) / "review"
        downloads = folder / "site/downloads"
        downloads.mkdir(parents=True)
        if site_only:
            recovery(folder / "site")
        else:
            build.snapshot(work)
            build.stamp(work, products)
            for key, info in products.items():
                build.package(work, key, downloads / info["archive"])
                notes = "\n".join("- " + n for n in info["notes"]) + "\n"
                (folder / (key + ".md")).write_text(notes)
            build.test(work, products)
            versions = {k: products[k]["version"] if k in products else build.last_release(k, p)[0]
                        for k, p in PRODUCTS.items()}
            build.website(work, versions)
            shutil.copytree(work / "site", folder / "site", dirs_exist_ok=True)
        if head != git("rev-parse", "HEAD") or (not dirty and not site_only and git("status", "--porcelain")):
            raise RuntimeError("Source changed during preparation")
        manifest = dict(products=products, head=head, dirty=dirty, files=hashes(folder))
        publish.save(folder / "manifest.json", manifest)
        code = digest((folder / "manifest.json").read_bytes())[:16]
        dest = OUT / code
        if not dest.exists():
            folder.rename(dest)
        load(code)
        print(f"\nReview {dest}")
        for name, checksum in manifest["files"].items():
            if name.endswith(".zip"):
                print(checksum, name)
        if dirty:
            print("Working-tree preview. Commit reviewed changes and prepare again for publication.")
        else:
            print(f"After release approval run python3 release.py publish {code}")
        return code


def load(code):
    if not re.fullmatch("[a-f0-9]{16}", code):
        raise ValueError("Invalid review ID")
    folder = OUT / code
    raw = (folder / "manifest.json").read_bytes()
    if digest(raw)[:16] != code or any(p.is_symlink() for p in folder.rglob("*")):
        raise ValueError("Release manifest or paths changed")
    data = json.loads(raw)
    actual = hashes(folder)
    actual.pop("manifest.json")
    if actual != data["files"]:
        raise ValueError("Prepared files changed. Prepare again.")
    return folder, data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action")
    for action in ("plan", "prepare"):
        sub.add_parser(action).add_argument("--only", choices=PRODUCTS, action="append", default=[])
    sub.add_parser("prepare-site", help="Recover the existing 0.9.1 website from committed files")
    for action in ("check", "publish", "resolve", "backfill"):
        cmd = sub.add_parser(action)
        cmd.add_argument("id")
        if action in ("resolve", "backfill"):
            cmd.add_argument("addon", choices=PRODUCTS)
            cmd.add_argument("store", choices=["wago", "curseforge"])
        if action == "resolve":
            cmd.add_argument("state", choices=["sent", "retry"])
    args = parser.parse_args()
    if args.action in (None, "plan", "prepare"):
        products = build.plan(getattr(args, "only", []))
        explain(products)
        if args.action == "prepare":
            prepare(products)
        return
    if args.action == "prepare-site":
        prepare({}, True)
        return
    folder, manifest = load(args.id)
    if args.action == "check":
        explain(manifest["products"])
        remote = publish.website_check(folder)
        for name in hashes(folder / "site/downloads"):
            print(name, "already deployed" if "downloads/" + name in remote else "pending website upload")
        run(*publish.SSH, "sudo -n rsync --version")
        print("GitHub", run("gh", "repo", "view", publish.REPO, "--json", "viewerPermission"))
        for info in manifest["products"].values():
            for store in info["stores"]:
                publish.token(store)
                print(store, "credential present")
        print("Read-only check passed. No uploads attempted.")
        return
    with (OUT / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        if args.action == "publish":
            publish.publish(folder, manifest)
        else:
            info = manifest["products"][args.addon]
            if args.store not in info["stores"]:
                # A store project created after release can take the exact existing ZIP.
                build.plan()  # validate all IDs and reject duplicates
                project = PRODUCTS[args.addon].get("stores", {}).get(args.store)
                if not project or git("status", "--porcelain") or manifest["dirty"]:
                    raise ValueError("Commit the new store ID in products.json and use a published review ID")
                if git("rev-parse", info["tag"]) != manifest["head"]:
                    raise ValueError("The tag does not match this review")
                info["stores"][args.store] = project
            if args.action == "backfill":
                if manifest["dirty"] or git("rev-parse", info["tag"]) != manifest["head"]:
                    raise ValueError("Select an already published version")
                publish.token(args.store)
                publish.deliver(args.addon, info, args.store, folder)
                return
            path = publish.receipt(args.addon, info, args.store)
            record = json.loads(path.read_text())
            if (record["state"] != "pending" or record["project"] != info["stores"][args.store]
                    or record["sha256"] != manifest["files"]["site/downloads/" + info["archive"]]):
                raise ValueError("Only a matching pending upload can be resolved")
            publish.save(path, dict(record, state=args.state))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, KeyError, subprocess.CalledProcessError, zipfile.BadZipFile) as exc:
        sys.exit(f"Release stopped. {exc}")
