#!/usr/bin/env python3
"""Sum the frame watch (`-PillieFrameWatch 1`) in one or more flow app.log files.

Usage: Pillie/scripts/frame-watch.py FLOW_DIR_OR_APP_LOG...
Prints one line per log and a JSON object with every second the app dropped a frame.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

SECOND = re.compile(r"PILLIE_WATCH frames=(\d+) dropped=(\d+) worst=([0-9.]+)ms hz=(\d+)")
GAP = re.compile(r"PILLIE_WATCH_GAP gap=([0-9.]+)ms")
TIME = re.compile(r"\d\d:\d\d:\d\d\.\d+")


def summarize(log: Path) -> dict:
    frames = dropped = 0
    worst = 0.0
    seconds = 0
    gaps: list[float] = []
    bad: list[dict] = []
    for line in log.read_text(errors="replace").splitlines():
        if match := SECOND.search(line):
            seconds += 1
            f, d, w = int(match[1]), int(match[2]), float(match[3])
            frames += f
            dropped += d
            worst = max(worst, w)
            if d:
                stamp = TIME.search(line)
                bad.append({"at": stamp[0] if stamp else None, "frames": f, "dropped": d, "worst_ms": w})
        elif match := GAP.search(line):
            gaps.append(float(match[1]))
    gaps.sort()
    return {
        "log": str(log),
        "seconds": seconds,
        "frames": frames,
        "dropped": dropped,
        "dropped_per_100": round(100 * dropped / max(1, frames + dropped), 2),
        "worst_ms": worst,
        "gaps_over_50ms": sum(g > 50 for g in gaps),
        "longest_gaps_ms": gaps[-5:][::-1],
        "bad_seconds": bad,
    }


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__.strip(), file=sys.stderr)
        return 64
    results = []
    for arg in sys.argv[1:]:
        path = Path(arg)
        log = path / "app.log" if path.is_dir() else path
        if not log.exists():
            print(f"error: no {log}", file=sys.stderr)
            return 1
        result = summarize(log)
        if result["seconds"] == 0:
            print(f"error: no PILLIE_WATCH lines in {log}; was the app launched with -PillieFrameWatch 1?", file=sys.stderr)
            return 1
        results.append(result)
        print(
            f"{log}: {result['seconds']} s, {result['frames']} frames, {result['dropped']} dropped "
            f"({result['dropped_per_100']} per 100), worst {result['worst_ms']:.1f} ms"
        )
    print(json.dumps(results, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
