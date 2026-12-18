"""Network writes only occur on explicit publication of a reviewed build."""
import http.client
import json
import os
import re
import secrets

from .build import ROOT, OUT, git, run, digest, hashes

REPO = "fakerdog1/mages-bff"
SSH = ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10"]


def website_target():
    def setting(key):
        path = ROOT / ".secrets" / ("website-" + key + ".txt")
        return os.getenv("BFF_WEBSITE_" + key.upper()) or (path.read_text().strip() if path.exists() else "")

    host, web = setting("host"), setting("root")
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9._-]*", host):
        raise ValueError("Set the website SSH alias in BFF_WEBSITE_HOST or .secrets/website-host.txt")
    if not re.fullmatch(r"(/[a-zA-Z0-9_-][a-zA-Z0-9._-]*)+", web):
        raise ValueError("Set an absolute deploy path in BFF_WEBSITE_ROOT or .secrets/website-root.txt")
    return host, web


def check_rsync():
    host, _ = website_target()
    run(*SSH, host, "sudo -n rsync --version")


def token(store):
    path = ROOT / ".secrets" / (store + "-token.txt")
    value = os.getenv(store.upper() + "_TOKEN") or (path.read_text().strip() if path.exists() else "")
    if not value or not re.fullmatch(r"[!-~]+", value):
        raise ValueError(f"Missing or malformed {store} token")
    return value


def upload(store, project, name, version, channel, notes, archive):
    if store == "curseforge" and re.fullmatch(r"[1-9]\d*", project):
        host = "wow.curseforge.com"
        endpoint = f"/api/projects/{project}/upload-file"
        auth = {"X-Api-Token": token(store)}
        meta = dict(displayName=f"{name} {version}", changelog=notes, changelogType="markdown",
                    gameVersions=[17053], releaseType="release" if channel == "stable" else channel)
    elif store == "wago" and re.fullmatch(r"[A-Za-z0-9]+", project):
        host = "addons.wago.io"
        endpoint = f"/api/projects/{project}/version"
        auth = {"Authorization": "Bearer " + token(store)}
        meta = dict(label=version, stability="stable" if channel == "release" else channel,
                    changelog=notes, supported_forever_patches=["1.60.1"])
    else:
        raise ValueError("Invalid upload destination")
    # Keep credentials in memory, never in process arguments, files or returned errors.
    boundary = secrets.token_hex(24)
    body = (f'--{boundary}\r\nContent-Disposition: form-data; name="metadata"\r\n\r\n'
            f'{json.dumps(meta)}\r\n--{boundary}\r\n'
            f'Content-Disposition: form-data; name="file"; filename="{archive.name}"\r\n'
            'Content-Type: application/zip\r\n\r\n').encode() + archive.read_bytes() + f"\r\n--{boundary}--\r\n".encode()
    client = http.client.HTTPSConnection(host, timeout=120)
    try:
        client.request("POST", endpoint, body, {**auth, "User-Agent": "bff-release", "Accept": "application/json",
                                               "Content-Type": f"multipart/form-data; boundary={boundary}"})
        response = client.getresponse()
        data = response.read()
        if store == "wago" and response.status == 201:
            return "created"
        if store == "curseforge" and response.status in (200, 201):
            file_id = json.loads(data).get("id")
            if isinstance(file_id, int) and file_id > 0:
                return str(file_id)
        raise RuntimeError(f"{store} did not confirm the upload (HTTP {response.status})")
    finally:
        client.close()


def save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")
    temp.replace(path)


def receipt(key, info, store):
    return OUT / "receipts" / key / info["version"] / (store + ".json")


def deliver(key, info, store, folder):
    path = receipt(key, info, store)
    archive = folder / "site/downloads" / info["archive"]
    fingerprint = dict(project=info["stores"][store], sha256=digest(archive.read_bytes()))
    if path.exists():
        record = json.loads(path.read_text())
        if not all(record[k] == v for k, v in fingerprint.items()):
            raise RuntimeError(f"{key} {store} already attempted with different contents or project")
        if record["state"] == "sent":
            print(f"{key} {store} already sent")
            return
        if record["state"] != "retry":
            raise RuntimeError(f"Check {key} {store} upload in dashboard before resolving {path}")
    # A process killed between sending a POST and writing its receipt must not double-post.
    save(path, dict(**fingerprint, state="pending"))
    result = upload(store, fingerprint["project"], info["name"], info["version"], info["channel"],
                    (folder / (key + ".md")).read_text(), archive)
    save(path, dict(**fingerprint, state="sent", confirmation=result))
    print(key, store, result)


def remote_hashes():
    host, web = website_target()
    text = run(*SSH, host, f"cd {web} && find downloads -maxdepth 1 -type f -name '*.zip' -exec sha256sum {{}} +")
    return {name: checksum for checksum, name in (line.split(None, 1) for line in text.splitlines())}


def website_check(folder):
    remote = remote_hashes()
    uploads = hashes(folder / "site/downloads")
    for name, checksum in uploads.items():
        previous = remote.get("downloads/" + name)
        if previous and previous != checksum:
            raise RuntimeError(f"Refusing to overwrite an existing version with different bytes: {name}")
    for page in (folder / "site").rglob("*"):
        if page.suffix in (".html", ".txt"):
            for name in re.findall(r"downloads/([\w.-]+\.zip)", page.read_text()):
                if name not in uploads and "downloads/" + name not in remote:
                    raise RuntimeError(f"Missing website dependency {name} referenced by {page.name}")
    return remote


def deploy(folder):
    # Upload and verify the downloads before switching the links. No --delete, so
    # historical downloads and server-managed endpoints remain untouched.
    host, web = website_target()
    site = folder / "site"
    remote = website_check(folder)
    sync = ["rsync", "-rc", "--delay-updates", "--chmod=D755,F644", "--rsync-path=sudo -n rsync",
            "-e", " ".join(SSH)]
    for name, checksum in hashes(site / "downloads").items():
        if remote.get("downloads/" + name) != checksum:
            run(*sync, "--ignore-existing", site / "downloads" / name, host + ":" + web + "/downloads/")
    uploaded = remote_hashes()
    for name, checksum in hashes(site / "downloads").items():
        if uploaded.get("downloads/" + name) != checksum:
            raise RuntimeError(f"Website ZIP verification failed for {name}")
    run(*sync, "--exclude=/downloads/", str(site) + "/", host + ":" + web + "/")
    lines = "\n".join(f"{h}  {name}" for name, h in hashes(site).items()) + "\n"
    run(*SSH, host, f"cd {web} && sha256sum --quiet -c -", input=lines)
    print("Verified website and downloads on server")


def github_release(key, info, folder, head):
    tag = info["tag"]
    existing = git("ls-remote", "--refs", "origin", "refs/tags/" + tag)
    if existing:
        if existing.split()[0] != head:
            raise RuntimeError(f"{tag} already points to another revision")
        release = json.loads(run("gh", "release", "view", tag, "-R", REPO, "--json", "assets,isDraft"))
        expected = "sha256:" + digest((folder / "site/downloads" / info["archive"]).read_bytes())
        if release["isDraft"] or not any(a["name"] == info["archive"] and a.get("digest") == expected for a in release["assets"]):
            raise RuntimeError(f"Inspect existing GitHub release {tag} before continuing")
    else:
        flags = [] if info["channel"] == "stable" else ["--prerelease"]
        run("gh", "release", "create", tag, "-R", REPO, "--target", head, "--title",
            f"{info['name']} {info['version']}", "--notes-file", folder / (key + ".md"),
            *flags, folder / "site/downloads" / info["archive"])
    git("fetch", "origin", f"refs/tags/{tag}:refs/tags/{tag}")
    print("Verified GitHub tag", tag)


def publish(folder, manifest):
    head = manifest["head"]
    if head != git("rev-parse", "HEAD") or git("branch", "--show-current") != "main":
        raise RuntimeError("Publish from the prepared main revision")
    if git("remote", "get-url", "--push", "origin") not in (f"git@github.com:{REPO}.git", f"https://github.com/{REPO}.git"):
        raise RuntimeError("Unexpected GitHub remote")
    if manifest["dirty"] or git("status", "--porcelain"):
        raise RuntimeError("Preview only. Commit the reviewed source and prepare again before publishing.")
    remote = git("ls-remote", "origin", "refs/heads/main").split()[0]
    git("merge-base", "--is-ancestor", remote, head)
    website_check(folder)
    check_rsync()
    permission = json.loads(run("gh", "repo", "view", REPO, "--json", "viewerPermission"))
    if permission["viewerPermission"] not in ("WRITE", "MAINTAIN", "ADMIN"):
        raise RuntimeError("The GitHub CLI account cannot publish to this repository")
    git("fetch", "origin", "--tags", "--no-recurse-submodules")
    from .build import PRODUCTS, last_release
    for key, product in PRODUCTS.items():
        current, ref = last_release(key, product)
        info = manifest["products"].get(key)
        if not info:
            if current != manifest["versions"][key]:
                raise RuntimeError("Website release links changed. Prepare again.")
            continue
        if current != info["previous"] and not (current == info["version"] and git("rev-parse", ref) == head):
            raise RuntimeError("Release baseline changed. Prepare again.")
        for store in info["stores"]:
            token(store)
    git("push", "origin", "HEAD:refs/heads/main")
    for key, info in manifest["products"].items():
        for store in info["stores"]:
            deliver(key, info, store, folder)
    deploy(folder)
    for key, info in manifest["products"].items():
        github_release(key, info, folder, head)
