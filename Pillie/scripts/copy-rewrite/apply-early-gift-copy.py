#!/usr/bin/env python3
"""Write the early gift copy (ADR 0008, 2026-12-08) into Commerce and Notifications.

The source of truth is early-gift-copy.json next to this script: `keys` names
each catalog key by a short id, `locales` holds the words per AppLanguage
code. Every value is a plain string.

    python3 Pillie/scripts/copy-rewrite/apply-early-gift-copy.py          # write
    python3 Pillie/scripts/copy-rewrite/apply-early-gift-copy.py --check  # fail if a catalog differs or a locale is missing
"""

from __future__ import annotations

import json
import re
import sys
from collections import Counter
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
APP_DIR = SCRIPT_DIR.parents[1] / "Pillie"
DATA = SCRIPT_DIR / "early-gift-copy.json"

APP_LANGUAGE_CODES = [
    "ar", "bn", "ca", "cs", "da", "de", "el", "en", "es", "fi", "fr", "gu",
    "hi", "hr", "hu", "id", "it", "ja", "kn", "ko", "ml", "mr", "ms", "nb", "nl",
    "or", "pa", "pl", "pt-BR", "pt-PT", "ro", "ru", "sk", "sl", "sv", "ta", "te",
    "th", "tr", "uk", "ur", "vi", "zh-Hans", "zh-Hant",
]

SPECIFIER = re.compile(r"%(?:\d+\$)?(?:lld|@|d)|%%")
PRODUCT = "Pillie Plus"


def check(keys: dict, locales: dict) -> list[str]:
    errors = [f"missing locale: {code}" for code in APP_LANGUAGE_CODES if code not in locales]
    errors += [f"unknown locale: {code}" for code in locales if code not in APP_LANGUAGE_CODES]
    english = locales.get("en", {})
    for code, words in locales.items():
        for short in keys:
            value = words.get(short)
            if not value:
                errors.append(f"{code}: missing {short}")
                continue
            if Counter(SPECIFIER.findall(value)) != Counter(SPECIFIER.findall(english.get(short, ""))):
                errors.append(f"{code}: {short} specifiers differ from en")
            if PRODUCT in english.get(short, "") and PRODUCT not in value:
                errors.append(f"{code}: {short} lost the product name {PRODUCT}")
        errors += [f"{code}: unknown key {short}" for short in words if short not in keys]
    return errors


def apply(keys: dict, locales: dict) -> dict[str, str]:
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
                    code: {"stringUnit": {"state": "translated", "value": locales[code][short]}}
                    for code in APP_LANGUAGE_CODES
                    if short in locales.get(code, {})
                },
            }
        outputs[str(path)] = json.dumps(catalog, ensure_ascii=False, indent=2) + "\n"
    return outputs


def main() -> int:
    data = json.loads(DATA.read_text(encoding="utf-8"))
    keys, locales = data["keys"], data["locales"]
    errors = check(keys, locales)
    outputs = apply(keys, locales)
    if "--check" in sys.argv:
        stale = [Path(path).name for path, text in outputs.items() if Path(path).read_text(encoding="utf-8") != text]
        errors += [f"{name} is out of date; run {Path(__file__).name}" for name in stale]
        if errors:
            print("\n".join(f"FAIL: {error}" for error in errors))
            return 1
        print(f"ok: {len(keys)} early gift keys in {len(APP_LANGUAGE_CODES)} locales, specifiers match English")
        return 0
    if errors:
        print("\n".join(f"FAIL: {error}" for error in errors))
        return 1
    for path, text in outputs.items():
        Path(path).write_text(text, encoding="utf-8")
    print(f"wrote {len(keys)} keys for {len(locales)} locales")
    return 0


if __name__ == "__main__":
    sys.exit(main())
