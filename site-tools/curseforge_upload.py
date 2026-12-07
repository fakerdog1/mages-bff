# Uploads a release zip to the CurseForge project. Token: .secrets/curseforge-token.txt (never printed).
# Run: python3 site-tools/curseforge_upload.py <project id> <version> "<changelog markdown>" [beta|release|alpha]
import json, os, sys, subprocess
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
project, version, changelog = sys.argv[1], sys.argv[2], sys.argv[3]
release = sys.argv[4] if len(sys.argv) > 4 else "beta"
FOREVER_1_60_1 = 17053  # from /api/game/versions, type "WoW Forever"
zip_path = os.path.join(ROOT, "site", "downloads", "mages-bff-%s.zip" % version)
assert os.path.exists(zip_path), zip_path
token = open(os.path.join(ROOT, ".secrets", "curseforge-token.txt")).read().strip()
meta = {"changelog": changelog, "changelogType": "markdown", "displayName": "Mage's BFF %s" % version,
        "gameVersions": [FOREVER_1_60_1], "releaseType": release}
cfg = 'header = "X-Api-Token: %s"\nuser-agent = "mages-bff-uploader"\n' % token
r = subprocess.run(["curl", "-sS", "-K", "-", "-w", "\nHTTP %{http_code}\n", "--form-string", "metadata=" + json.dumps(meta),
                    "-F", "file=@" + zip_path, "https://wow.curseforge.com/api/projects/%s/upload-file" % project],
                   input=cfg, capture_output=True, text=True)
print(r.stdout[-600:], r.stderr[-300:])
