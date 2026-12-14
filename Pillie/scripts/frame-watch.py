#!/usr/bin/env python3
"""Sum the frame watch (`-PillieFrameWatch 1`) in one or more flow app.log files.

Usage: Pillie/scripts/frame-watch.py [--steps] FLOW_DIR_OR_APP_LOG...
Prints one line per log and a JSON object with every second the app dropped a frame.

A flow folder also has steps.jsonl, so each gap is charged to the step that was running.
A step that reads the accessibility tree (`wait`, `shot`, a tap by id) stalls the app
itself, so its gaps count as `harness_dropped` and the rest as `app_dropped`. `--steps`
prints the steps that dropped frames, worst first.
"""

from __future__ import annotations

import json
import re
import sys
from datetime import datetime
from pathlib import Path

SECOND = re.compile(r"PILLIE_WATCH frames=(\d+) dropped=(\d+) worst=([0-9.]+)ms hz=(\d+)")
GAP = re.compile(r"PILLIE_WATCH_GAP gap=([0-9.]+)ms hz=(\d+)")
TIME = re.compile(r"\d\d:\d\d:\d\d\.\d+")
STAMP = re.compile(r"\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d+")
READS_TREE = ("launch", "fresh", "wait ", "gone ", "expect", "shot ", "tap --id", "tap --label", "tap --value", "drag ", "openurl ")


def lost_frames(gap_ms: float, hz: int) -> int:
    return max(round(gap_ms * hz / 1000) - 1, 1)


def batch_part(step: str, offset: float, before: str) -> str:
    """The part of an `axe batch` line that was running `offset` seconds into it.

    A sleep is named by what ran before it, since that is what the app was still answering.
    """
    at = 0.0
    acted = before
    for part in step.removeprefix("batch: ").split(";"):
        words = part.split()
        if words[0] == "sleep":
            at += float(words[1])
            name = f"after {acted}"
        else:
            at += float(words[words.index("--duration") + 1]) if "--duration" in words else 0.3
            acted = name = part
        if offset < at:
            break
    return name


def load_steps(folder: Path) -> list[dict]:
    path = folder / "steps.jsonl"
    if not path.exists():
        return []
    rows = [json.loads(line) for line in path.read_text().splitlines() if line.strip()]
    return [row for row in rows if "end" in row]


def charge(gaps: list[dict], steps: list[dict]) -> list[dict]:
    """One row per step that lost frames: the step, the frames lost, the worst gap."""
    by_step: dict[tuple, dict] = {}
    for gap in gaps:
        owner = None
        for index, step in enumerate(steps):
            # Up to the next step's start: the runner's own bookkeeping between two steps is this step's aftermath.
            until = steps[index + 1]["end"] - steps[index + 1]["ms"] / 1000 if index + 1 < len(steps) else step["end"]
            if step["end"] - step["ms"] / 1000 <= gap["epoch"] <= max(until, step["end"]):
                owner = index
                break
        if owner is None:
            continue
        step = steps[owner]
        name = step["step"]
        harness = name.startswith(READS_TREE) and gap["epoch"] <= step["end"]
        # A selector tap reads the tree, then touches: from the touch on, the app owns the frames.
        if "tap_ms" in step and gap["epoch"] - gap["ms"] / 1000 >= step["end"] - step["tap_ms"] / 1000:
            harness = False
        if name.startswith("batch: "):
            before = steps[owner - 1]["step"] if owner else "launch"
            name = batch_part(name, gap["epoch"] - (step["end"] - step["ms"] / 1000), before)
        row = by_step.setdefault((owner, name, harness), {"step": name, "index": owner, "harness": harness, "dropped": 0, "worst_ms": 0.0})
        row["dropped"] += gap["lost"]
        row["worst_ms"] = max(row["worst_ms"], gap["ms"])
    return sorted(by_step.values(), key=lambda row: -row["dropped"])


def summarize(log: Path) -> dict:
    frames = dropped = 0
    worst = 0.0
    seconds = 0
    gaps: list[dict] = []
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
            stamp = STAMP.search(line)
            epoch = datetime.strptime(stamp[0], "%Y-%m-%d %H:%M:%S.%f").timestamp() if stamp else 0.0
            ms = float(match[1])
            gaps.append({"ms": ms, "epoch": epoch, "lost": lost_frames(ms, int(match[2]))})
    sizes = sorted(gap["ms"] for gap in gaps)
    result = {
        "log": str(log),
        "seconds": seconds,
        "frames": frames,
        "dropped": dropped,
        "dropped_per_100": round(100 * dropped / max(1, frames + dropped), 2),
        "worst_ms": worst,
        "gaps_over_50ms": sum(size > 50 for size in sizes),
        "longest_gaps_ms": sizes[-5:][::-1],
        "bad_seconds": bad,
    }
    steps = load_steps(log.parent)
    if steps:
        charged = charge(gaps, steps)
        app = [row for row in charged if not row["harness"]]
        result["app_dropped"] = sum(row["dropped"] for row in app)
        result["app_worst_ms"] = max((row["worst_ms"] for row in app), default=0.0)
        result["harness_dropped"] = sum(row["dropped"] for row in charged if row["harness"])
        result["steps"] = charged
    return result


def main() -> int:
    args = [arg for arg in sys.argv[1:] if arg != "--steps"]
    show_steps = len(args) != len(sys.argv) - 1
    if not args:
        print(__doc__.strip(), file=sys.stderr)
        return 64
    results = []
    for arg in args:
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
        if "steps" in result and result["longest_gaps_ms"] and not result["steps"]:
            print(
                "  warning: no gap fell inside a step. The log's stamps are local time; "
                "read it on the machine, or in the time zone, that ran the flow.",
                file=sys.stderr,
            )
        if "steps" in result:
            print(
                f"  app {result['app_dropped']} dropped, worst {result['app_worst_ms']:.1f} ms; "
                f"harness (accessibility reads) {result['harness_dropped']} dropped"
            )
            if show_steps:
                for row in result["steps"]:
                    kind = "harness" if row["harness"] else "app"
                    print(f"  {row['dropped']:3d} dropped, worst {row['worst_ms']:6.1f} ms  [{kind}] {row['step']}")
    if not show_steps:
        print(json.dumps(results, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
