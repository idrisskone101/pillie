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
PORCELAIN_MERGE = re.compile(r"\bgh\s+pr\s+merge\b([^|;&\n]*)")
API_MERGE = re.compile(r"pulls/(\d+)/(?:merge|ccr/auto_merge)\b")
PULL_NUMBER = re.compile(r"(?:^|\s|/pull/)(\d+)(?=\s|$)")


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
                "swift-taste": (scripts / "check-swift-taste.py", []),
                "verify-flows": (scripts / "check-verify-flows.py", []),
                "pr-proof": (
                    scripts / "check-pr-proof.py",
                    ["--agent-merge", "--base", f"origin/{base_ref}", "--head", head_sha, "--body-file", str(body)],
                ),
            }
            failed = []
            for name, (script, arguments) in checks.items():
                if not script.is_file():
                    failed.append(f"{name}:\nthe branch predates this gate; merge origin/{base_ref} into {head_ref} first")
                    continue
                result = run(["python3", str(script), *arguments], tree)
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
    api = API_MERGE.search(command)
    if api and re.search(r"(-X|--method)\s*PUT\b", command):
        return gate(api.group(1))
    porcelain = PORCELAIN_MERGE.search(command)
    if not porcelain:
        return 0
    number = PULL_NUMBER.search(porcelain.group(1))
    if not number:
        return block("name the pull request by number, as in `gh pr merge 123 --squash`, so the gate can check it")
    return gate(number.group(1))


if __name__ == "__main__":
    raise SystemExit(main())
