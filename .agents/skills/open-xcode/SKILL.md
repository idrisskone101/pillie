---
name: open-xcode
description: Opens the current Pillie git worktree in Xcode 27. Use when the user says /open-xcode, open Xcode, launch Xcode, or wants Xcode on this branch or worktree.
---

# Open Xcode

Run immediately. Do not ask first.

**Xcode 27 is `/Applications/Xcode.app`** (27A266a or later). The launcher finds it on its own: `xcode-env.sh` picks the first installed Xcode that reports version 27. Do not export `PILLIE_DEVELOPER_DIR` or `PILLIE_XCODE27_DEVELOPER_DIR` to a hard-coded path: if that app is missing, `simctl` finds no simulators and the launch fails with "no iPhone 17 Pro simulator is available".

```bash
git_root="$(git rev-parse --show-toplevel)"
launcher="/Users/idrisskone/Developer/Pillie/Pillie/scripts/open-xcode.sh"
if [[ -x "$launcher" ]]; then
  "$launcher" "$git_root"
else
  "$git_root/Pillie/scripts/open-xcode.sh"
fi
```

Prefer the orchestration checkout's script so older worktrees still get the current resolver. Pass the current git root so Xcode opens **this** checkout, not `main`.

If the printed `Xcode:` app is not Xcode 27 (check with `xcodebuild -version`), or the launcher fails, open the project directly:

```bash
open -a /Applications/Xcode.app "$git_root/Pillie/Pillie.xcodeproj"
```

Report the printed Worktree, Branch, Xcode, and Project paths. Remind the user to pick **iPhone 17 Pro**, not My Mac.
