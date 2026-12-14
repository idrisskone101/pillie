#!/usr/bin/env python3
"""Census of SF Symbols, system fonts and raw letter spacing left in the app (ENG-262).

The A2 redesign draws every icon from the custom set (`PillieIcon`) and every
line in Allo (`Font.pillie`). This lists what still bypasses them.

    python3 Pillie/scripts/type-icon-census.py            # summary + unlisted findings
    python3 Pillie/scripts/type-icon-census.py --all      # every finding, listed or not
    python3 Pillie/scripts/type-icon-census.py --strict   # exit 1 on an unlisted finding

A finding is "listed" when a line in type-icon-census-allowlist.txt names its
file (path relative to Pillie/Pillie/, or a folder ending in /) and a snippet of
the source line. Every allowlist line carries a reason after `#`.
"""

from __future__ import annotations

import argparse
import re
import sys
from collections import Counter
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "Pillie"
ALLOWLIST = Path(__file__).with_name("type-icon-census-allowlist.txt")

KINDS: dict[str, re.Pattern[str]] = {
    "symbol": re.compile(r"Image\(systemName:|systemImage:|UIImage\(systemName:"),
    "system-font": re.compile(
        r"\.font\(\.(system|largeTitle|title[23]?|headline|subheadline|body|callout|footnote|caption2?)\b"
        r"|Font\.system\(|UIFont\.(systemFont|boldSystemFont|preferredFont|monospacedSystemFont)\("
    ),
    "tracking": re.compile(r"\.(tracking|kerning)\("),
}

# Theme/ owns the font cascade and the script-aware tracking modifier itself.
SKIPPED_DIRS = ("Theme/",)


@dataclass(frozen=True)
class Finding:
    kind: str
    path: str
    line: int
    text: str


@dataclass(frozen=True)
class Allowed:
    path: str
    snippet: str
    reason: str

    def covers(self, finding: Finding) -> bool:
        path_ok = finding.path.startswith(self.path) if self.path.endswith("/") else finding.path == self.path
        return path_ok and (self.snippet == "*" or self.snippet in finding.text)


def scan() -> list[Finding]:
    findings: list[Finding] = []
    for source in sorted(ROOT.rglob("*.swift")):
        rel = source.relative_to(ROOT).as_posix()
        if rel.startswith(SKIPPED_DIRS):
            continue
        for number, raw in enumerate(source.read_text(encoding="utf-8").splitlines(), start=1):
            code = raw.split("//", 1)[0]
            for kind, pattern in KINDS.items():
                if pattern.search(code):
                    findings.append(Finding(kind, rel, number, raw.strip()))
    return findings


def load_allowlist() -> list[Allowed]:
    entries: list[Allowed] = []
    if not ALLOWLIST.exists():
        return entries
    for raw in ALLOWLIST.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        body, _, reason = line.partition("#")
        path, _, snippet = body.strip().partition("|")
        if not reason.strip():
            sys.exit(f"allowlist line has no reason: {raw}")
        entries.append(Allowed(path.strip(), snippet.strip() or "*", reason.strip()))
    return entries


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--all", action="store_true", help="print listed findings too")
    parser.add_argument("--strict", action="store_true", help="exit 1 on an unlisted finding")
    args = parser.parse_args()

    allowlist = load_allowlist()
    findings = scan()
    unlisted = [f for f in findings if not any(a.covers(f) for a in allowlist)]
    unused = [a for a in allowlist if not any(a.covers(f) for f in findings)]

    totals = Counter(f.kind for f in findings)
    open_counts = Counter(f.kind for f in unlisted)
    for kind in KINDS:
        print(f"{kind:12} total {totals[kind]:4}   listed {totals[kind] - open_counts[kind]:4}   unlisted {open_counts[kind]:4}")

    shown = findings if args.all else unlisted
    if shown:
        print()
    for f in shown:
        reason = next((a.reason for a in allowlist if a.covers(f)), None)
        tag = f"listed: {reason}" if reason else "UNLISTED"
        print(f"{f.kind:12} {f.path}:{f.line}  {f.text}\n{'':12} {tag}")

    for a in unused:
        print(f"stale allowlist entry: {a.path}|{a.snippet}", file=sys.stderr)

    return 1 if args.strict and (unlisted or unused) else 0


if __name__ == "__main__":
    sys.exit(main())
