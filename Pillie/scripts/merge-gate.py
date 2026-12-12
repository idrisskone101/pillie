#!/usr/bin/env python3
"""PreToolUse hook: refuse to merge a pull request whose gates are red.

Claude Code runs this before every Bash command. A command that does not merge
a pull request passes straight through. A merge command checks out the PR head
in a throwaway worktree and runs swift-taste, verify-flows and pr-proof there.
Exit 2 blocks the merge and shows the reason to the agent.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

REPO = "idrisskone101/pillie"
REPO_ROOT = Path(__file__).resolve().parents[2]
MERGE_COMMAND = re.compile(r"gh\s+pr\s+merge\s+(\d+)|pulls/(\d+)/(?:merge|ccr/auto_merge)\b")


def run(args: list[str], cwd: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(args, cwd=cwd, capture_output=True, text=True)


def block(reason: str) -> int:
    print(f"merge-gate: blocked. {reason}", file=sys.stderr)
    return 2


def gate(number: str) -> int:
    pull = run(["gh", "api", f"repos/{REPO}/pulls/{number}"], REPO_ROOT)
    if pull.returncode != 0:
        return block(f"could not read PR {number}: {pull.stderr.strip()[:300]}")
    data = json.loads(pull.stdout)
    head_ref, head_sha, base_ref = data["head"]["ref"], data["head"]["sha"], data["base"]["ref"]
    fetch = run(["git", "fetch", "--quiet", "origin", head_ref, base_ref], REPO_ROOT)
    if fetch.returncode != 0:
        return block(f"could not fetch {head_ref} and {base_ref}: {fetch.stderr.strip()[:300]}")

    with tempfile.TemporaryDirectory(prefix="pillie-merge-gate-") as tmp:
        tree = Path(tmp) / "tree"
        added = run(["git", "worktree", "add", "--quiet", "--detach", str(tree), head_sha], REPO_ROOT)
        if added.returncode != 0:
            return block(f"could not check out {head_sha[:8]}: {added.stderr.strip()[:300]}")
        try:
            body = Path(tmp) / "body.md"
            body.write_text(data.get("body") or "", encoding="utf-8")
            scripts = tree / "Pillie" / "scripts"
            checks = {
                "swift-taste": ["python3", str(scripts / "check-swift-taste.py")],
                "verify-flows": ["python3", str(scripts / "check-verify-flows.py")],
                "pr-proof": [
                    "python3", str(scripts / "check-pr-proof.py"),
                    "--base", f"origin/{base_ref}", "--head", head_sha, "--body-file", str(body),
                ],
            }
            failed = []
            for name, command in checks.items():
                if not Path(command[1]).is_file():
                    failed.append(f"{name}:\nthe branch predates this gate; merge origin/{base_ref} into {head_ref} first")
                    continue
                result = run(command, tree)
                if result.returncode != 0:
                    failed.append(f"{name}:\n{(result.stdout + result.stderr).strip()[-1500:]}")
        finally:
            run(["git", "worktree", "remove", "--force", str(tree)], REPO_ROOT)
    if failed:
        return block(f"PR {number} at {head_sha[:8]} fails its gates. Fix them, do not go around them.\n\n" + "\n\n".join(failed))
    return 0


def main() -> int:
    try:
        command = json.load(sys.stdin).get("tool_input", {}).get("command", "")
    except (json.JSONDecodeError, AttributeError):
        return 0
    match = MERGE_COMMAND.search(command)
    if not match:
        return 0
    return gate(match.group(1) or match.group(2))


if __name__ == "__main__":
    raise SystemExit(main())
