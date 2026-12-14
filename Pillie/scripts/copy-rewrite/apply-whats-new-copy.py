#!/usr/bin/env python3
"""Write the What's New panel copy into Localizable.xcstrings.

The source of truth is whats-new-copy.tsv next to this script: one column
per key, a `comment` row, then one row per AppLanguage code. The script
refuses to write when any locale is missing or empty, drops any `whats_new.`
key the table no longer has, and running it twice changes nothing.

    python3 Pillie/scripts/copy-rewrite/apply-whats-new-copy.py          # write
    python3 Pillie/scripts/copy-rewrite/apply-whats-new-copy.py --check  # fail if the catalog differs
"""

from __future__ import annotations

import csv
import json
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]
TABLE = SCRIPT_DIR / "whats-new-copy.tsv"
CATALOG = REPO_ROOT / "Pillie" / "Localizable.xcstrings"

APP_LANGUAGE_CODES = [
    "ar", "bn", "ca", "cs", "da", "de", "el", "en", "es", "fi", "fr", "gu",
    "hi", "hr", "hu", "id", "it", "ja", "kn", "ko", "ml", "mr", "ms", "nb", "nl",
    "or", "pa", "pl", "pt-BR", "pt-PT", "ro", "ru", "sk", "sl", "sv", "ta", "te",
    "th", "tr", "uk", "ur", "vi", "zh-Hans", "zh-Hant",
]


def read_table() -> dict[str, dict]:
    with TABLE.open(newline="", encoding="utf-8") as handle:
        rows = {row[0]: row[1:] for row in csv.reader(handle, delimiter="\t", quoting=csv.QUOTE_NONE)}
    keys = rows.pop("key")
    comments = rows.pop("comment")
    missing = sorted(set(APP_LANGUAGE_CODES) - set(rows))
    extra = sorted(set(rows) - set(APP_LANGUAGE_CODES))
    errors = [f"missing locale row: {code}" for code in missing]
    errors += [f"unknown locale row: {code}" for code in extra]
    entries: dict[str, dict] = {}
    for column, key in enumerate(keys):
        values = {}
        for code in APP_LANGUAGE_CODES:
            row = rows.get(code, [])
            value = row[column].strip() if column < len(row) else ""
            if not value:
                errors.append(f"{key}: empty {code}")
            values[code] = value
        entries[key] = {"comment": comments[column], "values": values}
    if errors:
        sys.exit("\n".join(errors))
    return entries


def apply(catalog: dict, entries: dict[str, dict]) -> dict:
    strings = catalog["strings"]
    for stale in [key for key in strings if key.startswith("whats_new.") and key not in entries]:
        del strings[stale]
    for key, entry in entries.items():
        strings[key] = {
            "comment": entry["comment"],
            "localizations": {
                code: {"stringUnit": {"state": "translated", "value": entry["values"][code]}}
                for code in APP_LANGUAGE_CODES
            },
        }
    return catalog


def main() -> int:
    entries = read_table()
    original = CATALOG.read_text(encoding="utf-8")
    updated = json.dumps(apply(json.loads(original), entries), ensure_ascii=False, indent=2) + "\n"
    if "--check" in sys.argv:
        if updated != original:
            print(f"FAIL: {CATALOG.name} is out of date; run {Path(__file__).name}")
            return 1
        print(f"ok: {len(entries)} What's New keys match in {len(APP_LANGUAGE_CODES)} locales")
        return 0
    CATALOG.write_text(updated, encoding="utf-8")
    print(f"wrote {len(entries)} What's New keys in {len(APP_LANGUAGE_CODES)} locales")
    return 0


if __name__ == "__main__":
    sys.exit(main())
