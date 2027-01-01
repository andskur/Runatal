#!/usr/bin/env python3
"""Generate Keyboard/Generated/RuneBindruneTables.swift from Rundata bindrune counts.

Usage:
  python3 scripts/generate-bindrune-tables.py --input /path/to/bindrunes.json
  python3 scripts/generate-bindrune-tables.py --input /path/to/bindrunes.json --check
"""

from __future__ import annotations

import argparse
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT_PATH = ROOT / "Keyboard" / "Generated" / "RuneBindruneTables.swift"


def swift_str(value: str) -> str:
    escaped = value.replace("\\", "\\\\").replace('"', '\\"')
    return f'"{escaped}"'


def load_drawn(data: dict, script_key: str) -> list[str]:
    entries = data.get("scripts", {}).get(script_key, [])
    seen: set[str] = set()
    result: list[str] = []
    for entry in entries:
        if entry.get("drawn"):
            runes = str(entry["runes"])
            if runes and runes not in seen:
                seen.add(runes)
                result.append(runes)
    return sorted(result)


def render_set(items: list[str], indent: str = "        ") -> str:
    if not items:
        return ""
    chunks: list[str] = []
    row: list[str] = []
    for item in items:
        row.append(swift_str(item))
        if len(row) == 8:
            chunks.append(indent + ", ".join(row) + ",")
            row = []
    if row:
        chunks.append(indent + ", ".join(row) + ",")
    return "\n".join(chunks)


def generate(input_path: pathlib.Path) -> str:
    data = json.loads(input_path.read_text(encoding="utf-8"))
    elder = load_drawn(data, "elder-futhark")
    younger = load_drawn(data, "younger-futhark")
    medieval = load_drawn(data, "medieval-runes")

    return f"""// Generated from Rundata bindrune counts (Uppsala University, ODbL, own counts).
// Do not edit by hand. Pure Swift value types with zero engine dependencies.

import Foundation

enum RuneBindruneTables {{
    /// Drawn Elder Futhark bindrune combinations ({len(elder)}).
    static let elder: Set<String> = [
{render_set(elder)}
    ]

    /// Drawn Younger Futhark bindrune combinations ({len(younger)}).
    static let younger: Set<String> = [
{render_set(younger)}
    ]

    /// Drawn Medieval rune bindrune combinations ({len(medieval)}).
    static let medieval: Set<String> = [
{render_set(medieval)}
    ]

    static func drawnCombinations(for row: RuneKeyboardRow) -> Set<String> {{
        switch row {{
        case .elder: return elder
        case .younger: return younger
        case .medieval: return medieval
        case .angloSaxon: return []
        }}
    }}
}}
"""


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate compact Swift bindrune tables for the keyboard extension.")
    parser.add_argument("--input", type=pathlib.Path, required=True, help="Path to bindrunes JSON file.")
    parser.add_argument("--check", action="store_true", help="Exit non-zero if generated file differs.")
    args = parser.parse_args()

    rendered = generate(args.input)
    if args.check:
        if not OUT_PATH.exists():
            print(f"Missing {OUT_PATH}", file=sys.stderr)
            return 1
        existing = OUT_PATH.read_text(encoding="utf-8")
        if existing != rendered:
            print(f"{OUT_PATH} is out of date.", file=sys.stderr)
            return 1
        return 0

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_text(rendered, encoding="utf-8")
    print(f"Wrote {OUT_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
