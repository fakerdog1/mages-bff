# Uploads a release zip to the Wago project. Token: .secrets/wago-token.txt (never printed).
# Run: python3 site-tools/wago_upload.py <version> "<changelog markdown>" [stable|beta|alpha]
import json, os, sys, subprocess
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
version, changelog = sys.argv[1], sys.argv[2]
stability = sys.argv[3] if len(sys.argv) > 3 else "beta"
zip_path = os.path.join(ROOT, "site", "downloads", "mages-bff-%s.zip" % version)
assert os.path.exists(zip_path), zip_path
token = open(os.path.join(ROOT, ".secrets", "wago-token.txt")).read().strip()
meta = {"label": version, "stability": stability, "changelog": changelog, "supported_forever_patches": ["1.60.1"]}
cfg = 'header = "Authorization: Bearer %s"\nheader = "Accept: application/json"\n' % token
r = subprocess.run(["curl", "-sS", "-K", "-", "-w", "\nHTTP %{http_code}\n", "--form-string", "metadata=" + json.dumps(meta),
                    "-F", "file=@" + zip_path, "https://addons.wago.io/api/projects/bGoYBk60/version"],
                   input=cfg, capture_output=True, text=True)
print(r.stdout[-600:], r.stderr[-300:])
