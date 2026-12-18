"""Build the standalone shop directly from the core and service manifests."""
import argparse
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
# The order here is also the load order. Each group has its own WoW namespace.
EDITION = HERE / "Enchanter"
NAME = "BFFEnchanter"
COMPONENTS = (("BFF", "core"), ("BFF_Enchanting", "enchanting"))


def files():
    toc = (EDITION / f"{NAME}.toc").read_text(encoding="utf-8")
    for path in ["Start.lua", "Bindings.xml"]:
        yield path, (EDITION / path).read_bytes()
    for path in ["LICENSE", "CREDITS.md"]:
        yield path, (ROOT / path).read_bytes()
    for folder, key in COMPONENTS:
        manifest = ROOT / folder / f"{folder}.toc"
        toc += "\n"
        for line in manifest.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            path = Path(line.replace("\\", "/"))
            if path.is_absolute() or ".." in path.parts or path.suffix != ".lua":
                raise ValueError(f"Unsupported manifest entry: {line}")
            source = (manifest.parent / path).read_text(encoding="utf-8-sig")
            # Leave each Lua chunk intact. Its ... receives the same private table as
            # every other file in its original addon, including files with early returns.
            wrapped = (f"local addon, bundle = ...\nif not bundle.{key} then return end\n"
                       f"local function loadFile(...)\n{source}\nend\nloadFile(addon, bundle.{key})\n")
            target = f"{folder}/{path.as_posix()}"
            toc += target.replace("/", "\\") + "\n"
            yield target, wrapped.encode("utf-8")
    yield f"{NAME}.toc", toc.encode("utf-8")


def build(dest):
    contents = list(files())
    if len({path.lower() for path, _ in contents}) != len(contents):
        raise ValueError("Duplicate path in addon manifests")
    dest.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(dest, "w") as archive:
        for path, data in contents:
            entry = ZipInfo(f"{NAME}/{path}")
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, data, compress_type=ZIP_DEFLATED)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip", type=Path)
    build(parser.parse_args().zip)
