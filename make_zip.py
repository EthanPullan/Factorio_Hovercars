"""Build the release zip for the mod portal: python make_zip.py [output folder]"""
import json
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CONTENTS = (
    "info.json", "changelog.txt", "thumbnail.png", "LICENSE", "LICENSE-graphics.md",
    "*.lua", "graphics/*.png", "locale/*/*.cfg", "migrations/*",
)

info = json.loads((ROOT / "info.json").read_text())
name = f"{info['name']}_{info['version']}"
target = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT) / f"{name}.zip"

with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as archive:
    for pattern in CONTENTS:
        files = sorted(ROOT.glob(pattern))
        if not files:
            sys.exit(f"Nothing matches {pattern}")
        for file in files:
            archive.write(file, f"{name}/{file.relative_to(ROOT).as_posix()}")

print(f"{target} ({target.stat().st_size / 1e6:.1f} MB)")
