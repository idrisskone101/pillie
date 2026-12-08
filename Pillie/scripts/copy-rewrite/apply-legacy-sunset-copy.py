#!/usr/bin/env python3
"""Write the legacy sunset copy (ADR 0008) into Commerce and Notifications.

The source of truth is legacy-sunset-copy.json next to this script: `keys`
names each catalog key by a short id, `locales` holds the words per
AppLanguage code. Three shapes:

- a plain string;
- a plural object (`one`, `few`, `many`, `other`, ...), every form with the
  number in it, as Xcode requires;
- for `strip.line`, a `format` with `%#@days@` plus the plural forms of the
  `days` substitution, which read `%arg`.

Two kinds of key are built from parts so a sentence is written once:
`wall.subtitle` is `wall.subtitle.no_early_price` + `early`, and
`ended.<method>` is `ended.<method>.no_early_price` + `early`. `early`
carries its own leading space where the language uses one.

    python3 Pillie/scripts/copy-rewrite/apply-legacy-sunset-copy.py          # write
    python3 Pillie/scripts/copy-rewrite/apply-legacy-sunset-copy.py --check  # fail if a catalog differs or a locale is missing
"""

from __future__ import annotations

import json
import re
import sys
from collections import Counter
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
APP_DIR = SCRIPT_DIR.parents[1] / "Pillie"
DATA = SCRIPT_DIR / "legacy-sunset-copy.json"

APP_LANGUAGE_CODES = [
    "ar", "bn", "ca", "cs", "da", "de", "el", "en", "es", "fi", "fr", "gu",
    "hi", "hr", "hu", "id", "it", "ja", "kn", "ko", "ml", "mr", "ms", "nb", "nl",
    "or", "pa", "pl", "pt-BR", "pt-PT", "ro", "ru", "sk", "sl", "sv", "ta", "te",
    "th", "tr", "uk", "ur", "vi", "zh-Hans", "zh-Hant",
]

# CLDR cardinal categories each locale must fill for a whole-number plural.
PLURAL_CATEGORIES = {
    "ar": ["zero", "one", "two", "few", "many", "other"],
    "cs": ["one", "few", "many", "other"],
    "sk": ["one", "few", "many", "other"],
    "pl": ["one", "few", "many", "other"],
    "ru": ["one", "few", "many", "other"],
    "uk": ["one", "few", "many", "other"],
    "hr": ["one", "few", "other"],
    "ro": ["one", "few", "other"],
    "sl": ["one", "two", "few", "other"],
    "id": ["other"], "ja": ["other"], "ko": ["other"], "ms": ["other"],
    "th": ["other"], "vi": ["other"], "zh-Hans": ["other"], "zh-Hant": ["other"],
}
DEFAULT_CATEGORIES = ["one", "other"]

DERIVED = {
    "wall.subtitle": "wall.subtitle.no_early_price",
    "ended.pill": "ended.pill.no_early_price",
    "ended.patch": "ended.patch.no_early_price",
    "ended.ring": "ended.ring.no_early_price",
}

SPECIFIER = re.compile(r"%(?:\d+\$)?(?:lld|@|d)|%#@\w+@|%arg|%%")


def unit(value: str) -> dict:
    return {"stringUnit": {"state": "translated", "value": value}}


def specifiers(value: str) -> Counter:
    return Counter(re.sub(r"%(\d+)\$", "%", token) for token in SPECIFIER.findall(value))


def flatten(value) -> list[str]:
    return [value] if isinstance(value, str) else list(value.values())


def localization(code: str, value) -> dict:
    if isinstance(value, str):
        return unit(value)
    if "format" in value:
        forms = {name: unit(text) for name, text in value.items() if name != "format"}
        return {
            "stringUnit": {"state": "translated", "value": value["format"]},
            "substitutions": {
                "days": {"argNum": 1, "formatSpecifier": "lld", "variations": {"plural": forms}}
            },
        }
    return {"variations": {"plural": {name: unit(text) for name, text in value.items()}}}


def resolve(data: dict) -> tuple[dict[str, dict], list[str]]:
    """Returns {short id: {code: value}} and every problem found."""
    keys = data["keys"]
    errors: list[str] = []
    resolved: dict[str, dict] = {short: {} for short in keys}
    for code in APP_LANGUAGE_CODES:
        words = data["locales"].get(code)
        if words is None:
            errors.append(f"missing locale: {code}")
            continue
        for short, spec in keys.items():
            if short in DERIVED:
                base = words.get(DERIVED[short])
                value = None if base is None or "early" not in words else base + words["early"]
            else:
                value = words.get(short)
            if value is None:
                errors.append(f"{code}: missing {short}")
                continue
            if spec["kind"] in ("plural", "days"):
                wanted = PLURAL_CATEGORIES.get(code, DEFAULT_CATEGORIES)
                have = [name for name in value if name != "format"]
                if sorted(have) != sorted(wanted):
                    errors.append(f"{code}: {short} plural forms {have}, want {wanted}")
            resolved[short][code] = value
    return resolved, errors


def check_specifiers(keys: dict, resolved: dict) -> list[str]:
    errors = []
    for short, values in resolved.items():
        english = values.get("en")
        if english is None:
            continue
        for code, value in values.items():
            for name, text in ([("", value)] if isinstance(value, str) else value.items()):
                reference = english if isinstance(english, str) else english.get(name, english["other"])
                if specifiers(text) != specifiers(reference):
                    errors.append(f"{code}: {short} {name} specifiers {dict(specifiers(text))} != en {dict(specifiers(reference))}")
            if "**" in "".join(flatten(english)) and "".join(flatten(value)).count("**") != 2:
                errors.append(f"{code}: {short} lost the ** bold markers")
    return errors


def apply(keys: dict, resolved: dict) -> dict[str, str]:
    outputs = {}
    for catalog_name in sorted({spec["catalog"] for spec in keys.values()}):
        path = APP_DIR / f"{catalog_name}.xcstrings"
        catalog = json.loads(path.read_text(encoding="utf-8"))
        for short, spec in keys.items():
            if spec["catalog"] != catalog_name:
                continue
            catalog["strings"][spec["key"]] = {
                "comment": spec["comment"],
                "localizations": {
                    code: localization(code, resolved[short][code])
                    for code in APP_LANGUAGE_CODES
                    if code in resolved[short]
                },
            }
        outputs[str(path)] = json.dumps(catalog, ensure_ascii=False, indent=2) + "\n"
    return outputs


def main() -> int:
    data = json.loads(DATA.read_text(encoding="utf-8"))
    keys = data["keys"]
    resolved, errors = resolve(data)
    errors += check_specifiers(keys, resolved)
    outputs = apply(keys, resolved)
    if "--check" in sys.argv:
        stale = [Path(path).name for path, text in outputs.items() if Path(path).read_text(encoding="utf-8") != text]
        errors += [f"{name} is out of date; run {Path(__file__).name}" for name in stale]
        if errors:
            print("\n".join(f"FAIL: {error}" for error in errors))
            return 1
        print(f"ok: {len(keys)} legacy sunset keys in {len(APP_LANGUAGE_CODES)} locales, specifiers match English")
        return 0
    for path, text in outputs.items():
        Path(path).write_text(text, encoding="utf-8")
    for error in errors:
        print(f"warn: {error}")
    print(f"wrote {len(keys)} keys for {len(data['locales'])} locales")
    return 0


if __name__ == "__main__":
    sys.exit(main())
