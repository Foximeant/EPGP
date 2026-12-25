#!/usr/bin/env python3
"""Собирает релизный zip EPLedger только из рантайм-файлов аддона.

В архив попадает одна папка EPLedger с .lua, .toc, XML-описаниями и
ресурсами. Тесты, README, dot-файлы, .hgignore и прочие служебные файлы
в поставку не входят.
"""
from __future__ import annotations

import argparse
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ADDON = "EPLedger"
RUNTIME_EXTENSIONS = {".lua", ".toc", ".xml", ".blp", ".tga", ".ttf", ".ogg"}


def build_archive(destination: Path) -> int:
    destination.parent.mkdir(parents=True, exist_ok=True)
    addon_dir = ROOT / ADDON
    if not addon_dir.is_dir():
        raise SystemExit(f"missing addon directory: {ADDON}")

    entries = [
        path
        for path in sorted(addon_dir.rglob("*"))
        if path.is_file() and path.suffix.lower() in RUNTIME_EXTENSIONS
    ]
    main_toc = f"{ADDON}/{ADDON}.toc"
    actual_tocs = {p.relative_to(ROOT).as_posix() for p in entries if p.suffix.lower() == ".toc"}
    if main_toc not in actual_tocs:
        raise SystemExit(f"main TOC is missing from package: {main_toc}")

    with zipfile.ZipFile(destination, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for path in entries:
            archive.write(path, path.relative_to(ROOT).as_posix())

    with zipfile.ZipFile(destination) as archive:
        bad = archive.testzip()
        if bad:
            raise SystemExit(f"corrupt archive member: {bad}")
        names = archive.namelist()
        if main_toc not in names:
            raise SystemExit("archive is missing EPLedger.toc")
        prefix = ADDON + "/"
        for name in names:
            if not name.startswith(prefix):
                raise SystemExit(f"unexpected archive member: {name}")
            if Path(name).suffix.lower() not in RUNTIME_EXTENSIONS:
                raise SystemExit(f"non-runtime file entered archive: {name}")
        if "EPLedger/modules/demo.lua" not in names:
            raise SystemExit("demo module should stay available for /epl demo")
    return len(entries)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path, help="путь к будущему zip")
    args = parser.parse_args()
    count = build_archive(args.output)
    print(f"{args.output}: {count} files, {args.output.stat().st_size} bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
