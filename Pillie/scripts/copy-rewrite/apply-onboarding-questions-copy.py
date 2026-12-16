#!/usr/bin/env python3
"""Write onboarding-questions-copy.json into Localizable.xcstrings and locked-copy.json.

The JSON maps each key to its comment and one value per locale. Every key must give exactly
the catalog's locales (read from onboarding.regimen.21_7). A key the catalog already has keeps
its place and its locale order; a new key goes at the end, `en` first. locked-copy.json gets the
en/de/it values: an existing entry is updated in place, a missing one is added with create true.

Rerunning gives the same files.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CATALOG = HERE.parents[1] / "Pillie" / "Localizable.xcstrings"
LOCKED = HERE / "locked-copy.json"
COPY = HERE / "onboarding-questions-copy.json"
LOCALE_MODEL = "onboarding.regimen.21_7"
LOCKED_LANGS = ("en", "de", "it")
ISSUE = "onboarding-questions"


def unit(value: str) -> dict:
    return {"stringUnit": {"state": "translated", "value": value}}


def problems_in(copy: dict, locales: set[str]) -> list[str]:
    problems = []
    for key, item in copy.items():
        if set(item["values"]) != locales:
            problems.append(f"{key}: locales differ: {sorted(set(item['values']) ^ locales)}")
        for locale, value in item["values"].items():
            if not value.strip():
                problems.append(f"{key} [{locale}]: empty")
            if "—" in value or "–" in value:
                problems.append(f"{key} [{locale}]: dash in prose")
            if "%" in value:
                problems.append(f"{key} [{locale}]: unexpected placeholder")
    return problems


def write_catalog(copy: dict) -> None:
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    strings = catalog["strings"]
    for key, item in copy.items():
        values = item["values"]
        entry = strings.setdefault(key, {"comment": item["comment"], "localizations": {}})
        entry["comment"] = item["comment"]
        localizations = entry["localizations"]
        for locale in ["en"] + sorted(set(values) - {"en"}):
            localizations[locale] = unit(values[locale])
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def write_locked(copy: dict) -> int:
    locked = json.loads(LOCKED.read_text(encoding="utf-8"))
    by_key = {(e["table"], e["key"]): e for e in locked["entries"]}
    added = 0
    for key, item in copy.items():
        entry = by_key.get(("Localizable", key))
        if entry is None:
            entry = {"issue": ISSUE, "table": "Localizable", "key": key, "create": True, "comment": item["comment"]}
            locked["entries"].append(entry)
            added += 1
        for lang in LOCKED_LANGS:
            entry[lang] = item["values"][lang]
    LOCKED.write_text(json.dumps(locked, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return added


def main() -> int:
    copy = json.loads(COPY.read_text(encoding="utf-8"))["strings"]
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    locales = set(catalog["strings"][LOCALE_MODEL]["localizations"])
    problems = problems_in(copy, locales)
    if problems:
        print("\n".join(problems), file=sys.stderr)
        return 1
    write_catalog(copy)
    added = write_locked(copy)
    print(f"wrote {len(copy)} keys in {len(locales)} locales; locked-copy: {added} added, {len(copy) - added} updated")
    return 0


if __name__ == "__main__":
    sys.exit(main())
