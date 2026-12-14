#!/usr/bin/env python3
"""Where Today, History, Settings and Garden start (feedback F1).

usage: tab-root-tops.py FLOW_DIR   (a `tab-root-tops` flow run)
Prints the frame of each tab's first elements, and fails unless all four tabs
start at the same x and y.
"""
import re, sys
from pathlib import Path

run = Path(sys.argv[1])
firsts = {}
for tab in ("today", "history", "settings", "garden"):
    outline = next(run.glob(f"*-{tab}.ax.txt")).read_text().splitlines()
    rows = []
    for line in outline:
        m = re.search(r'^\s+(\w+)\s+(?:#(\S+)\s+)?(?:"([^"]*)")?.*@(-?\d+),(-?\d+) (\d+)x(\d+)$', line)
        # Rows scrolled out of view and the status bar are not where a tab starts.
        if m and m.group(1) != "Application" and int(m.group(4)) >= 0 and int(m.group(5)) > 44:
            rows.append((m.group(1), m.group(2) or m.group(3) or "", int(m.group(4)), int(m.group(5))))
    top = min(y for _, _, _, y in rows)
    heading = next(r for r in rows if r[0] == "Heading")
    left = min(x for kind, _, x, _ in rows if kind in ("StaticText", "Heading"))
    firsts[tab] = (top, left)
    first = next(r for r in rows if r[3] == top)
    print(f"{tab:9} first content y {top} ({first[0]} {first[1]!r}), title y {heading[3]}, text starts at x {left}")
if len(set(firsts.values())) != 1:
    sys.exit(f"FAIL: the tabs do not start together: {firsts}")
print("ok: the four tabs start at the same x and y")
