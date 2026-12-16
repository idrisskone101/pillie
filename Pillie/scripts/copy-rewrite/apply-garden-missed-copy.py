#!/usr/bin/env python3
"""Write garden copy JSON files (ENG-292 shape) into Localizable.xcstrings.

Every locale must give every key, and a plural key must give exactly the CLDR categories the
catalog already uses for that locale (read from garden.hint.plants_to_go). The tray's
"Resting" under the can reuses the hint row's garden.status.resting.

Run directly with no argument for the ENG-292 file (garden-missed-copy.json), or pass another
copy JSON's filename (same shape) to apply it instead. A value can also be a substitution dict
-- {"_value": "%#@name@ for %2$lld", "_substitutions": {"name": {"argNum": 1,
"formatSpecifier": "lld", "plural": {category: text}}}} -- for a key with a plural argument
and a second, plain one; see apply-garden-can-copy.py.

`apply()` takes a `catalog_path` to write another catalog (see apply-trial-garden-copy.py).
Plural categories still come from Localizable's garden.hint.plants_to_go.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CATALOG = HERE.parents[1] / "Pillie" / "Localizable.xcstrings"
PLURAL_MODEL = "garden.hint.plants_to_go"
DEFAULT_JSON = "garden-missed-copy.json"
# Specific to ENG-292 (garden-missed-copy.json); other copy files carry none.
COPIED_BY_FILE = {
    DEFAULT_JSON: {"garden.can.label.resting": ("garden.status.resting", "Label under the watering can in the garden tray on a break day, when the garden rests [standard]")},
}


def unit(value: str) -> dict:
    return {"stringUnit": {"state": "translated", "value": value}}


def substitution_localization(value: dict, locale: str, key: str, model: dict, problems: list[str]) -> dict:
    subs = {}
    for name, sub in value["_substitutions"].items():
        wanted = set(model[locale]["variations"]["plural"])
        got = set(sub["plural"])
        if got != wanted:
            problems.append(f"{locale} {key} [{name}]: plural categories {sorted(got)} != {sorted(wanted)}")
        subs[name] = {
            "argNum": sub["argNum"],
            "formatSpecifier": sub["formatSpecifier"],
            "variations": {"plural": {category: unit(text) for category, text in sub["plural"].items()}},
        }
    return {"stringUnit": {"state": "translated", "value": value["_value"]}, "substitutions": subs}


def apply(json_name: str = DEFAULT_JSON, catalog_path: Path = CATALOG) -> int:
    copy = json.loads((HERE / json_name).read_text(encoding="utf-8"))
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    strings = catalog["strings"]
    model = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"][PLURAL_MODEL]["localizations"]
    problems = []
    if set(copy["locales"]) != set(model):
        problems.append(f"locales differ: {sorted(set(copy['locales']) ^ set(model))}")
    for index, key in enumerate(copy["keys"]):
        localizations = {}
        for locale, values in sorted(copy["locales"].items()):
            if len(values) != len(copy["keys"]):
                problems.append(f"{locale}: {len(values)} values for {len(copy['keys'])} keys")
                continue
            value = values[index]
            if isinstance(value, dict) and "_substitutions" in value:
                localizations[locale] = substitution_localization(value, locale, key, model, problems)
            elif isinstance(value, dict):
                wanted = set(model[locale]["variations"]["plural"])
                if set(value) != wanted:
                    problems.append(f"{locale} {key}: plural categories {sorted(value)} != {sorted(wanted)}")
                localizations[locale] = {"variations": {"plural": {category: unit(text) for category, text in value.items()}}}
            else:
                localizations[locale] = unit(value)
        strings[key] = {"comment": copy["comments"][key], "localizations": localizations}
    copied = COPIED_BY_FILE.get(json_name, {})
    for key, (source, comment) in copied.items():
        strings[key] = {"comment": comment, "localizations": json.loads(json.dumps(strings[source]["localizations"]))}
    if problems:
        print("\n".join(problems), file=sys.stderr)
        return 1
    catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {len(copy['keys']) + len(copied)} keys in {len(copy['locales'])} locales")
    return 0


def main() -> int:
    json_name = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_JSON
    return apply(json_name)


if __name__ == "__main__":
    sys.exit(main())
