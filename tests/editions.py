"""Exercise the actual standalone ZIP alone, with Shopper, and alongside Mage's BFF."""
from pathlib import Path
import subprocess
import sys
import tempfile
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
TEST = ROOT / "tests"


def run(*args):
    subprocess.run(args, cwd=work, check=True)


with tempfile.TemporaryDirectory() as folder:
    work = Path(folder)
    package = work / "standalone.zip"
    run(sys.executable, ROOT / "editions/build.py", package)
    with ZipFile(package) as archive:
        assert all(name.startswith("BFFEnchanter/") for name in archive.namelist())
        assert not any("BFF_Mage/" in name or "BFF_Professions/" in name for name in archive.namelist())
        archive.extractall(work)
    for locale in ("enUS", "frFR"):
        run("lua5.1", TEST / "shell.lua", locale, "fresh")
        run("lua5.1", TEST / "shell.lua", locale, "standalone")
    (work / "BFFShopper").symlink_to(ROOT / "BFFShopper")
    for locale in ("enUS", "frFR"):
        run("lua5.1", TEST / "enchantbook.lua", locale, "standalone")
    for addon in ("BFF", "BFF_Mage", "BFF_Enchanting", "BFF_Professions"):
        (work / addon).symlink_to(ROOT / addon)
    for locale in ("enUS", "frFR"):
        run("lua5.1", TEST / "enchantbook.lua", locale, "editions", TEST / "editions.lua")
