#!/usr/bin/env python3
"""Write the onboarding garden demo copy (garden-demo-copy.json) into the catalogs.

Localizable keys go through apply-garden-missed-copy.py. The trial line goes into
Commerce.xcstrings next to onboarding.blocking_setup.trial_line, with its
`.active_days` variant (TrialDayRule.copyKey), and must take the same shape per
locale as that line: the same plural categories, or a plain string where it has
one. locked-copy.json gets the en/de/it values. Rerunning gives the same files.

    python3 Pillie/scripts/copy-rewrite/apply-garden-demo-copy.py
"""

from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
COPY_JSON = "garden-demo-copy.json"
COMMERCE = HERE.parents[1] / "Pillie" / "Commerce.xcstrings"
LOCALIZABLE = HERE.parents[1] / "Pillie" / "Localizable.xcstrings"
LOCKED = HERE / "locked-copy.json"
TRIAL_MODEL = "onboarding.blocking_setup.trial_line"
ACTIVE_SUFFIX = ".active_days"
ISSUE = "garden-demo"
LOCKED_LANGS = ("en", "de", "it")


def load_localizable_writer():
    spec = importlib.util.spec_from_file_location("garden_copy", HERE / "apply-garden-missed-copy.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def unit(value: str) -> dict:
    return {"stringUnit": {"state": "translated", "value": value}}


def localization(value) -> dict:
    if isinstance(value, dict):
        return {"variations": {"plural": {category: unit(text) for category, text in value.items()}}}
    return unit(value)


def shape(entry: dict) -> object:
    plural = entry.get("variations", {}).get("plural")
    return sorted(plural) if plural else "plain"


def write_commerce(copy: dict) -> list[str]:
    commerce = copy["commerce"]
    catalog = json.loads(COMMERCE.read_text(encoding="utf-8"))
    strings = catalog["strings"]
    model = strings[TRIAL_MODEL]["localizations"]
    problems = []
    if set(commerce["locales"]) != set(model):
        problems.append(f"commerce locales differ: {sorted(set(commerce['locales']) ^ set(model))}")
    calendar, active = {}, {}
    for locale, (calendar_value, active_value) in sorted(commerce["locales"].items()):
        wanted = shape(model[locale])
        for value in (calendar_value, active_value):
            got = sorted(value) if isinstance(value, dict) else "plain"
            if got != wanted:
                problems.append(f"{locale} trial line: {got} != {wanted}")
        calendar[locale] = localization(calendar_value)
        active[locale] = localization(active_value)
    if problems:
        return problems
    base = commerce["base"]
    strings[base] = {"comment": commerce["comment"], "localizations": calendar}
    strings[base + ACTIVE_SUFFIX] = {"comment": commerce["active_comment"], "localizations": active}
    COMMERCE.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return []


def locked_entries(copy: dict) -> list[dict]:
    entries = []
    for index, key in enumerate(copy["keys"]):
        entry = {"issue": ISSUE, "table": "Localizable", "key": key, "create": True, "comment": copy["comments"][key]}
        entry.update({lang: copy["locales"][lang][index] for lang in LOCKED_LANGS})
        entries.append(entry)
    commerce = copy["commerce"]
    for offset, (key, comment) in enumerate([
        (commerce["base"], commerce["comment"]),
        (commerce["base"] + ACTIVE_SUFFIX, commerce["active_comment"]),
    ]):
        entry = {"issue": ISSUE, "table": "Commerce", "key": key, "create": True, "comment": comment}
        entry.update({lang: commerce["locales"][lang][offset] for lang in LOCKED_LANGS})
        entries.append(entry)
    return entries


def write_locked(copy: dict) -> None:
    data = json.loads(LOCKED.read_text(encoding="utf-8"))
    fresh = locked_entries(copy)
    keys = {(entry["table"], entry["key"]) for entry in fresh}
    data["entries"] = [entry for entry in data["entries"] if (entry["table"], entry["key"]) not in keys] + fresh
    LOCKED.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> int:
    copy = json.loads((HERE / COPY_JSON).read_text(encoding="utf-8"))
    if load_localizable_writer().apply(COPY_JSON):
        return 1
    problems = write_commerce(copy)
    if problems:
        print("\n".join(problems), file=sys.stderr)
        return 1
    write_locked(copy)
    print(f"wrote 2 Commerce keys and {len(copy['keys']) + 2} locked entries")
    return 0


if __name__ == "__main__":
    sys.exit(main())
