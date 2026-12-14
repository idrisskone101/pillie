---
name: poteto-mode
description: Loads pstack's poteto-mode in Claude Code without the user typing it. Use at the start of every Pillie engineering task (Idriss's standing rule), and for /poteto-mode, poteto, potato mode, or a brief that says to use poteto-mode.
---

# Poteto mode loader

pstack's own `poteto-mode` skill loads only when the user types `/pstack:poteto-mode`. This skill loads the same files for you. It holds no copy of pstack, so it cannot drift from the installed plugin.

## Load

1. Read `~/.claude/plugins/installed_plugins.json`. `<pstack>` is the `installPath` of `pstack@cursor-plugins`.
2. If that entry or folder is missing, run `claude plugin marketplace add cursor/plugins`, then `claude plugin install pstack@cursor-plugins`, and read the file again. If `<pstack>` is still missing, say so in one line and work from `AGENTS.md` alone.
3. Read `<pstack>/docs/harness/claude-code.md` in full.
4. Read `<pstack>/skills/poteto-mode/SKILL.md` in full. Follow it as if the user had typed `/pstack:poteto-mode` before the current task. Its relative paths start from that file, not from this one.

To run any other pstack skill, read `<pstack>/skills/<name>/SKILL.md` and follow it. The `Skill` tool refuses them.

## Pillie overrides

These win where pstack differs.

- Before commit, run `/simplify`. Claude Code has no `/deslop`.
- For shipped UI, use the `verify-pillie` skill. Claude Code has no `control-ui` or `control-cli`.
- Open a PR as a draft when the session's own instructions say so. Otherwise open it ready.
- Merge only as the Merging section of `AGENTS.md` allows.
- In an agent kickoff, the `worker.md` path is `<pstack>/skills/poteto-mode`. Give a `pstack:poteto-agent` the absolute path of `<pstack>/skills/poteto-mode/SKILL.md`, and tell it to read this file's Pillie overrides too.
