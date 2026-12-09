#!/usr/bin/env python3
"""Fail unless the elements with the given ids have the same frame in two flow outlines.

Usage: compare-ax-frames.py A.ax.txt B.ax.txt ID [ID...]
An outline line reads `Type  #id  "label"  =value  @x,y wxh`. Prints each id's frame in both.
"""

from __future__ import annotations

import re
import sys


def frames(path: str) -> dict[str, str]:
    found = {}
    for line in open(path, encoding="utf-8"):
        match = re.search(r"#(\S+).*?(@-?[\d.]+,-?[\d.]+ [\d.]+x[\d.]+)\s*$", line)
        if match:
            found.setdefault(match.group(1), match.group(2))
    return found


def main() -> int:
    if len(sys.argv) < 4:
        print(__doc__, file=sys.stderr)
        return 2
    first, second = frames(sys.argv[1]), frames(sys.argv[2])
    failed = False
    for name in sys.argv[3:]:
        a, b = first.get(name), second.get(name)
        same = a is not None and a == b
        failed |= not same
        print(f"{'same' if same else 'DIFFERENT'}  #{name}  {a}  {b}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
