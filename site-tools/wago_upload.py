"""Legacy Mage-only entry point. Prefer python3 release.py prepare and publish."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from releases.publish import ROOT, upload

if __name__ == "__main__":
    version, notes = sys.argv[1:3]
    print(upload("wago", "bGoYBk60", "Mage's BFF", version, sys.argv[3] if len(sys.argv) > 3 else "beta",
                 notes, ROOT / "site/downloads" / f"mages-bff-{version}.zip"))
