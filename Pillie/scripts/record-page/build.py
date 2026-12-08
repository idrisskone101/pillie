#!/usr/bin/env python3
"""Build docs/record.html, Ask a friend's invite page, from the string catalog.

The page text lives in Localizable.xcstrings under reminder_sound.recorder.web.*
so it ships in every app locale with the rest of the copy. The page embeds all
locales and picks one from navigator.languages.

    python3 Pillie/scripts/record-page/build.py           # write docs/record.html
    python3 Pillie/scripts/record-page/build.py --check   # fail if it is stale
"""

from __future__ import annotations

import html
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parents[2]
CATALOG = REPO_ROOT / "Pillie" / "Pillie" / "Localizable.xcstrings"
TEMPLATE = HERE / "record.html.in"
PAGE = REPO_ROOT / "docs" / "record.html"

PREFIX = "reminder_sound.recorder.web."
FIELDS = ("title", "subtitle", "get", "open", "open_hint", "nothing_happened", "android")
# Must match PillieAppStore.appleID and PillieAppStore.recordInviteURL.
APP_ID = "6759352439"
PAGE_URL = "https://idrisskone101.github.io/pillie/record"
RECORD_URL = "pillie://record"


def strings() -> dict[str, dict[str, str]]:
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]
    by_locale: dict[str, dict[str, str]] = {}
    for field in FIELDS:
        entry = catalog.get(PREFIX + field)
        if entry is None:
            sys.exit(f"error: {CATALOG.name} has no {PREFIX + field}")
        for locale, value in entry["localizations"].items():
            by_locale.setdefault(locale, {})[field] = value["stringUnit"]["value"]
    english = by_locale["en"]
    for locale, values in by_locale.items():
        missing = [f for f in FIELDS if f not in values]
        if missing:
            sys.exit(f"error: {locale} is missing {', '.join(PREFIX + f for f in missing)}")
    return {"en": english, **{k: v for k, v in sorted(by_locale.items()) if k != "en"}}


def render() -> str:
    by_locale = strings()
    blob = json.dumps(
        {locale: {f: values[f] for f in FIELDS} for locale, values in by_locale.items()},
        ensure_ascii=False,
        separators=(",", ":"),
    ).replace("</", "<\\/")
    page = TEMPLATE.read_text(encoding="utf-8")
    fills = {f: html.escape(by_locale["en"][f]) for f in FIELDS}
    fills.update(
        app_id=APP_ID,
        page_url=PAGE_URL,
        record_url=RECORD_URL,
        store_url=f"https://apps.apple.com/app/id{APP_ID}",
        strings=blob,
    )
    for name, value in fills.items():
        page = page.replace(f"@@{name}@@", value)
    if "@@" in page:
        sys.exit("error: record.html.in has a placeholder build.py does not fill")
    return page


def main() -> int:
    page = render()
    if "--check" in sys.argv[1:]:
        if not PAGE.exists() or PAGE.read_text(encoding="utf-8") != page:
            print(f"error: {PAGE.relative_to(REPO_ROOT)} is stale. Run make record-page.", file=sys.stderr)
            return 1
        print(f"ok: {PAGE.relative_to(REPO_ROOT)} matches the catalog")
        return 0
    PAGE.write_text(page, encoding="utf-8")
    print(f"wrote {PAGE.relative_to(REPO_ROOT)} ({len(page.encode('utf-8')) // 1024} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
