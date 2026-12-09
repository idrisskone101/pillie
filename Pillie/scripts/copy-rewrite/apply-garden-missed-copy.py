#!/usr/bin/env python3
"""Write a garden copy file into Localizable.xcstrings: garden-missed-copy.json (ENG-292) by
default, or the file named as the first argument (garden-home-copy.json, ENG-297).

Every locale must give every key, and a plural key must give exactly the CLDR categories the
catalog already uses for that locale (read from garden.hint.plants_to_go). The tray's
"Resting" under the can reuses the hint row's garden.status.resting.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CATALOG = HERE.parents[1] / "Pillie" / "Localizable.xcstrings"
PLURAL_MODEL = "garden.hint.plants_to_go"
COPIED = {"garden.can.label.resting": ("garden.status.resting", "Label under the watering can in the garden tray on a break day, when the garden rests [standard]")}


def unit(value: str) -> dict:
    return {"stringUnit": {"state": "translated", "value": value}}


def main() -> int:
    name = sys.argv[1] if len(sys.argv) > 1 else "garden-missed-copy.json"
    copy = json.loads((HERE / name).read_text(encoding="utf-8"))
    copied = COPIED if name == "garden-missed-copy.json" else {}
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    strings = catalog["strings"]
    model = strings[PLURAL_MODEL]["localizations"]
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
            if isinstance(value, dict):
                wanted = set(model[locale]["variations"]["plural"])
                if set(value) != wanted:
                    problems.append(f"{locale} {key}: plural categories {sorted(value)} != {sorted(wanted)}")
                localizations[locale] = {"variations": {"plural": {category: unit(text) for category, text in value.items()}}}
            else:
                localizations[locale] = unit(value)
        strings[key] = {"comment": copy["comments"][key], "localizations": localizations}
    for key, (source, comment) in copied.items():
        strings[key] = {"comment": comment, "localizations": json.loads(json.dumps(strings[source]["localizations"]))}
    if problems:
        print("\n".join(problems), file=sys.stderr)
        return 1
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {len(copy['keys']) + len(copied)} keys in {len(copy['locales'])} locales")
    return 0


if __name__ == "__main__":
    sys.exit(main())
