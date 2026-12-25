#!/usr/bin/env python3
"""Проверяет TOC EPLedger и файлы, которые он подключает.

Запуск: python3 tests/check_tocs.py [--tag v8.1.0]
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOC = ROOT / "EPLedger" / "EPLedger.toc"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", help="тег релиза; должен совпадать с версией из TOC")
    args = parser.parse_args()

    errors: list[str] = []
    if not TOC.is_file():
        print(f"ERROR: нет файла {TOC.relative_to(ROOT)}", file=sys.stderr)
        return 1

    fields: dict[str, str] = {}
    listed: list[str] = []
    for raw in TOC.read_text(encoding="utf-8-sig").splitlines():
        line = raw.strip()
        if not line:
            continue
        if line.startswith("##"):
            m = re.match(r"##\s*([^:]+):\s*(.*)$", line)
            if m:
                fields[m.group(1).strip()] = m.group(2).strip()
        elif not line.startswith("#"):
            listed.append(line.replace("\\", "/"))

    if fields.get("Interface") != "50400":
        errors.append(f"EPLedger.toc: Interface={fields.get('Interface')!r}, ожидалось '50400'")
    if fields.get("Title") != "EPLedger":
        errors.append(f"EPLedger.toc: Title={fields.get('Title')!r}, ожидалось 'EPLedger'")
    if fields.get("SavedVariables") != "EPLedger_DB":
        errors.append(f"EPLedger.toc: SavedVariables={fields.get('SavedVariables')!r}, ожидалось 'EPLedger_DB'")

    version = fields.get("Version")
    if not version:
        errors.append("EPLedger.toc: нет ## Version:")
    elif not re.fullmatch(r"\d+\.\d+\.\d+", version):
        errors.append(f"EPLedger.toc: Version={version!r}, ожидался формат X.Y.Z")

    if args.tag and version:
        expected = args.tag[1:] if args.tag.startswith("v") else args.tag
        if version != expected:
            errors.append(f"тег {args.tag!r} не совпадает с версией EPLedger {version!r}")

    if not listed:
        errors.append("EPLedger.toc: список файлов пуст")
    else:
        actual = {
            p.relative_to(ROOT / "EPLedger").as_posix().lower(): p
            for p in (ROOT / "EPLedger").rglob("*") if p.is_file()
        }
        for rel in listed:
            if not (ROOT / "EPLedger" / rel).is_file() and rel.lower() not in actual:
                errors.append(f"EPLedger.toc: нет файла {rel}")
            elif not (ROOT / "EPLedger" / rel).is_file():
                print(f"warning: EPLedger/{rel}: регистр имени отличается от файла на диске")

    for err in errors:
        print("ERROR:", err, file=sys.stderr)
    if not errors:
        print(f"EPLedger {version}: TOC и {len(listed)} подключённых файлов проверены.")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
