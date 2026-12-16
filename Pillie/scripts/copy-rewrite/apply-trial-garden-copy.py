#!/usr/bin/env python3
"""Write the trial-end garden copy into Notifications.xcstrings and Commerce.xcstrings.

trial-garden-notifications-copy.json and trial-garden-commerce-copy.json hold every locale.
Each goes through apply-garden-missed-copy.py's `apply()` (every locale gives every key,
plural categories match garden.hint.plants_to_go). Before that, every locale's placeholders
must match English, and where CLDR "one" also covers 21 or 101 the "one" form keeps %lld.
Then locked-copy.json gets the en/de/it values and honest-paywall-locales.json every other
locale of the Commerce keys. Those two record a substitution key by its format string only;
its plural forms live in the copy JSON. apply-locked-copy.py verify wants every plural form
to show the count, so a plural key whose en/de/it singular drops it is left out of
locked-copy.json. Rerunning gives the same files.

    python3 Pillie/scripts/copy-rewrite/apply-trial-garden-copy.py
"""

from __future__ import annotations

import importlib.util
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CATALOGS = HERE.parents[1] / "Pillie"
LOCKED = HERE / "locked-copy.json"
HONEST = HERE / "honest-paywall-locales.json"
# Table -> (copy JSON, locked-copy issue). Commerce keys sit with the honest-paywall keys.
TABLES = {
    "Notifications": ("trial-garden-notifications-copy.json", "trial-garden"),
    "Commerce": ("trial-garden-commerce-copy.json", "honest-paywall"),
}
LOCKED_LANGS = ("en", "de", "it")
TOKEN = re.compile(r"%(?:\d+\$)?(?:#@\w+@|lld|@)")
# CLDR "one" covers more than 1 here (21, 31... or 101), so a "one" form must show the count.
COUNT_IN_ONE = {"hr", "ru", "sl", "uk"}


def tokens(text: str) -> list[str]:
    return sorted(TOKEN.findall(text))


def placeholder_problems(english, value, lang: str, where: str) -> list[str]:
    if isinstance(english, str) or isinstance(value, str):
        same = isinstance(value, type(english)) and tokens(value) == tokens(english)
        return [] if same else [f"{where}: {value!r}"]
    if "_value" in english:
        problems = placeholder_problems(english["_value"], value.get("_value", ""), lang, where)
        theirs = value.get("_substitutions", {})
        if set(theirs) != set(english["_substitutions"]):
            return problems + [f"{where}: substitutions {sorted(theirs)}"]
        for name, sub in english["_substitutions"].items():
            if (theirs[name]["argNum"], theirs[name]["formatSpecifier"]) != (sub["argNum"], sub["formatSpecifier"]):
                problems.append(f"{where} [{name}]: argNum or formatSpecifier differs")
            problems += placeholder_problems(sub["plural"], theirs[name]["plural"], lang, f"{where} [{name}]")
        return problems
    wanted = tokens(english["other"])
    problems = [f"{where} {case}: {text!r}" for case, text in value.items() if not set(tokens(text)) <= set(wanted)]
    if tokens(value.get("other", "")) != wanted:
        problems.append(f"{where} other: {value.get('other')!r}")
    if lang in COUNT_IN_ONE and "%lld" in wanted and "%lld" not in value.get("one", "%lld"):
        problems.append(f"{where} one: {value['one']!r} must show %lld")
    return problems


def recorded(value):
    return value["_value"] if isinstance(value, dict) and "_value" in value else value


def lockable(value) -> bool:
    if not isinstance(value, dict) or "_value" in value:
        return True
    return all(tokens(text) == tokens(value["other"]) for text in value.values())


def load_writer():
    spec = importlib.util.spec_from_file_location("garden_copy", HERE / "apply-garden-missed-copy.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def main() -> int:
    copies = {table: json.loads((HERE / name).read_text(encoding="utf-8")) for table, (name, _) in TABLES.items()}
    problems = [
        problem
        for copy in copies.values()
        for index, key in enumerate(copy["keys"])
        for lang, values in copy["locales"].items()
        for problem in placeholder_problems(copy["locales"]["en"][index], values[index], lang, f"{lang} {key}")
    ]
    if problems:
        print("\n".join(problems), file=sys.stderr)
        return 1
    writer = load_writer()
    for table, (name, _) in TABLES.items():
        if writer.apply(name, CATALOGS / f"{table}.xcstrings"):
            return 1

    locked = json.loads(LOCKED.read_text(encoding="utf-8"))
    honest = json.loads(HONEST.read_text(encoding="utf-8"))
    ours, fresh = set(), {}
    for table, (_, issue) in TABLES.items():
        copy = copies[table]
        for index, key in enumerate(copy["keys"]):
            ours.add((table, key))
            if table == "Commerce":
                for lang, values in honest.items():
                    values[key] = recorded(copy["locales"][lang][index])
            if not all(lockable(copy["locales"][lang][index]) for lang in LOCKED_LANGS):
                continue
            entry = {"issue": issue, "table": table, "key": key, "create": True, "comment": copy["comments"][key]}
            entry.update({lang: recorded(copy["locales"][lang][index]) for lang in LOCKED_LANGS})
            fresh[(table, key)] = entry
    locked_count, unlocked = len(fresh), ours - set(fresh)
    kept = [item for item in locked["entries"] if (item["table"], item["key"]) not in unlocked]
    locked["entries"] = [fresh.pop((item["table"], item["key"]), item) for item in kept] + list(fresh.values())
    LOCKED.write_text(json.dumps(locked, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    HONEST.write_text(json.dumps(honest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"locked {locked_count} of {len(ours)} keys; synced {len(honest)} honest-paywall locales")
    return 0


if __name__ == "__main__":
    sys.exit(main())
