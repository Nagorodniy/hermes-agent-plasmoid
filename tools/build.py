#!/usr/bin/env python3
"""Build dist/org.viktor.hermesagent.plasmoid (zip installable with kpackagetool6)."""
from __future__ import annotations

import json
import stat
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PKG_ID = json.loads((ROOT / "metadata.json").read_text(encoding="utf-8"))["KPlugin"]["Id"]
OUT = ROOT / "dist" / f"{PKG_ID}.plasmoid"

INCLUDE_FILES = ["metadata.json", "LICENSE", "README.md", "README.ru.md", "CHANGELOG.md"]


def add(zf, rel, arcname=None):
    path = ROOT / rel
    info = zipfile.ZipInfo.from_file(path, arcname or rel)
    info.compress_type = zipfile.ZIP_DEFLATED
    mode = path.stat().st_mode
    if mode & stat.S_IXUSR:
        info.external_attr = (stat.S_IFREG | 0o755) << 16
    with open(path, "rb") as fh:
        zf.writestr(info, fh.read())


def main():
    OUT.parent.mkdir(exist_ok=True)
    if OUT.exists():
        OUT.unlink()
    with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED) as zf:
        for rel in INCLUDE_FILES:
            if (ROOT / rel).is_file():
                add(zf, rel)
        for path in sorted((ROOT / "contents").rglob("*")):
            if path.is_file() and "__pycache__" not in path.parts and not path.name.endswith(".pyc"):
                add(zf, path.relative_to(ROOT).as_posix())
    size = OUT.stat().st_size
    with zipfile.ZipFile(OUT) as zf:
        count = len(zf.namelist())
    print(f"Built {OUT.relative_to(ROOT)} ({count} files, {size / 1024:.1f} KiB)")


if __name__ == "__main__":
    main()
