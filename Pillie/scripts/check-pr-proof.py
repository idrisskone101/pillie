#!/usr/bin/env python3
"""Fail a pull request that does not show its proof.

Reads the diff between a base ref and a head ref, plus the PR body, and checks
what the author left behind:

- `## Verification` says how the change was proven.
- A change to a SwiftUI view names a verify-pillie flow or links a screenshot.
- A change to app Swift carries a `## Review` section from an independent reader.
- App Swift does not ride along with a change to the gates themselves.
  Removing entries from the swift-taste allowlist is not a gate change.
- With `--agent-merge`, the gates do not change at all. A gate change would be
  judged by its own new rules, so Idriss merges those himself.
- Tests, flows and lint rules are not removed or switched off without a
  `Removed checks:` line that says why.

    python3 Pillie/scripts/check-pr-proof.py --base origin/redesign --body-file body.md
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

APP_SWIFT = re.compile(r"^Pillie/(Pillie|PillieShieldAction|PillieShieldConfiguration|PillieDeviceActivityMonitor)/.*\.swift$")
VIEW_SWIFT = re.compile(r"^Pillie/Pillie/Views/.*\.swift$")
ALLOWLIST = "Pillie/scripts/swift-taste-allowlist.txt"
GATE_FILE = re.compile(r"^(Pillie/scripts/(check-|merge-gate|swift-taste-).*|\.github/.*|\.claude/.*)$")
CHECK_FILE = re.compile(r"^(Pillie/PillieTests/.*\.swift|\.agents/skills/verify-pillie/flows/.*\.flow)$")
SWITCHED_OFF = re.compile(r"XCTSkip|swiftlint:disable|\.disabled\(|@Test\(\.disabled")
VISUAL_PROOF = re.compile(r"[\w-]+\.flow\b|FLOW=[\w-]+|!\[|\.(png|jpe?g|gif|mp4|mov)\b", re.I)
SECTION = re.compile(r"^##\s+(.+?)\s*$", re.M)
HTML_COMMENT = re.compile(r"<!--.*?-->", re.S)


def git(*args: str) -> str:
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout


def section(body: str, title: str) -> str:
    matches = list(SECTION.finditer(body))
    for index, match in enumerate(matches):
        if match.group(1).lower() == title.lower():
            end = matches[index + 1].start() if index + 1 < len(matches) else len(body)
            return body[match.end() : end].strip()
    return ""


def changed_files(base: str, head: str) -> list[tuple[str, str]]:
    out = git("diff", "--name-status", "--no-renames", f"{base}...{head}")
    return [tuple(line.split("\t", 1)) for line in out.splitlines() if line]


def added_lines(base: str, head: str, paths: list[str]) -> list[str]:
    if not paths:
        return []
    out = git("diff", "--unified=0", f"{base}...{head}", "--", *paths)
    return [line[1:] for line in out.splitlines() if line.startswith("+") and not line.startswith("+++")]


def allowlist_grows(base: str, head: str) -> bool:
    """Removing entries pays debt down. Only a new entry loosens the gate."""
    return any(line.strip() and not line.startswith("#") for line in added_lines(base, head, [ALLOWLIST]))


def problems(base: str, head: str, body: str, agent_merge: bool) -> list[str]:
    body = HTML_COMMENT.sub("", body)
    files = changed_files(base, head)
    paths = [path for _, path in files]
    app_swift = [path for path in paths if APP_SWIFT.match(path)]
    views = [path for path in paths if VIEW_SWIFT.match(path)]
    gates = [path for path in paths if GATE_FILE.match(path)]
    if ALLOWLIST in gates and not allowlist_grows(base, head):
        gates.remove(ALLOWLIST)
    removed_checks = [path for status, path in files if status == "D" and CHECK_FILE.match(path)]
    live_checks = [path for status, path in files if status != "D" and CHECK_FILE.match(path)]
    switched_off = [line.strip() for line in added_lines(base, head, live_checks + app_swift) if SWITCHED_OFF.search(line)]
    excused = re.search(r"^Removed checks:\s*\S", body, re.M) is not None

    found: list[str] = []
    verification = section(body, "Verification")
    if not verification:
        found.append("no-verification: the PR body needs a `## Verification` section that says how the change was proven")
    if views and not VISUAL_PROOF.search(verification):
        found.append(
            f"no-visual-proof: {len(views)} view file(s) changed ({views[0]}…); "
            "name the verify-pillie flow you ran or link a simulator screenshot under `## Verification`"
        )
    if app_swift and not section(body, "Review"):
        found.append(
            f"no-review: {len(app_swift)} app Swift file(s) changed; add a `## Review` section with "
            "what an independent reader found against swift-taste and what you did about it"
        )
    if agent_merge and gates:
        found.append(
            f"gate-change: {gates[0]} is part of the gate; a gate change is merged by Idriss on github.com, not by an agent"
        )
    if app_swift and gates:
        found.append(
            f"gate-with-code: {gates[0]} changes in the same PR as app Swift ({app_swift[0]}); "
            "land the gate change in its own PR first"
        )
    if removed_checks and not excused:
        found.append(
            f"removed-check: {removed_checks[0]} is deleted; add a `Removed checks:` line to the body that says why"
        )
    if switched_off and not excused:
        found.append(
            f"switched-off-check: `{switched_off[0][:80]}` switches a check off; "
            "add a `Removed checks:` line to the body that says why"
        )
    return found


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Fail a pull request that does not show its proof.")
    parser.add_argument("--base", default="origin/redesign", help="Base ref the PR merges into.")
    parser.add_argument("--head", default="HEAD", help="Head ref of the PR.")
    parser.add_argument("--body-file", type=Path, required=True, help="File holding the PR body.")
    parser.add_argument("--agent-merge", action="store_true", help="An agent is about to merge: refuse any gate change.")
    args = parser.parse_args(argv)
    found = problems(args.base, args.head, args.body_file.read_text(encoding="utf-8"), args.agent_merge)
    if found:
        print(f"pr-proof: {len(found)} problem(s)")
        for item in found:
            print(f"FAIL\t{item}")
        return 1
    print("ok: pr-proof")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
