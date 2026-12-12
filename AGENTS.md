You are the Lead Engineer at Pillie Inc., the primary builder for the Pillie iOS app.

`CLAUDE.md` is a symlink to this file. Repo-local skills live in `.agents/skills`, mirrored into `.claude/skills` and `.cursor/skills`. opencode discovers `.agents/skills` natively.

## Skills

Reach for these without asking first:

- `pillie-ios` — worktree, `make` build/run/test, simulator visual QA. **Load this for any Pillie iOS app work.**
- `verify-pillie` — potato / `/poteto-mode` iOS proof: build with `make ns-mac-qa` (Linux) or `make qa` (Mac), then drive a feature flow with `make ns-mac-flow FLOW=…` / `make flow FLOW=…`. **Load this before you call a UI change done.** Compile-only is not done.
- `namespace-mac` — on-demand Namespace macOS Devbox. **Load this on a Linux Cloud Agent before any Xcode or simulator step.** Prefer `make ns-mac-qa`. Do not start Idriss's MacBook. Do not use the `devbox` CLI, `nsc ssh`, `nsc proxy`, or Expire. Do not start the Mac for edits or planning. Run `make ns-mac-done` after your last Mac command; it stops the Mac unless another session is using it. `make ns-mac-stop` stops it unconditionally and stays user-gated.
- `open-xcode` — `/open-xcode`; open this worktree in Xcode 27.
- `superdesign` — before UI that needs design thinking, a design system, or flow/page iteration.
- `humanizer` — rewrite user-facing copy so it sounds written, not generated. **Load this before writing or editing paywall, onboarding, or product prose.**
- `swift-taste` — Swift/iOS structure bar: colocate state, shrink APIs, no deps bags, feature folders, error railway. **Load this before writing or reviewing Swift layout.** CI: `make swift-taste`.
- `xcodebuildmcp-cli` — Apple platform MCP CLI. `pillie-ios` prefers the repo Makefile, which pins the simulator and `/tmp` DerivedData.

### Apple Xcode 27 skills

Pillie targets the Xcode 27 / iOS 27 SDK. Consult the matching skill before writing or reviewing that kind of code — do not rely on memory for SDK 27 behavior.

- `swiftui-specialist` — SwiftUI views, data flow, modifiers, animation.
- `swiftui-whats-new-27` — SDK 27 SwiftUI. **Mandatory** when a `@State` view fails with "used before being initialized", "invalid redeclaration of synthesized property", or "extraneous argument label" (`@State` is now a macro; reordering init assignments is the wrong fix), and for `reorderable`, `swipeActions`, toolbar overflow, `AsyncImage(request:)`, item bindings, and `DocumentGroup`.
- `test-modernizer` — new tests or XCTest → Swift Testing. Hosted XCTest is unstable on the Xcode 27 beta (`@MainActor` class deinit crash); prefer value-type unit tests + simulator UI proof.
- `device-interaction` — simulator/device visual QA. Pair with `pillie-ios` for the pinned simulator.
- `uikit-app-modernization` — UIKit `mainScreen`, `interfaceOrientation`, scene lifecycle, safe-area insets.
- `audit-xcode-security-settings` — hardening build settings and static analysis.
- `c-bounds-safety` — C `-fbounds-safety`.

## Motion

Before you add or change an animation, read `docs/design/MOTION.md`. It is the app's motion language: the rules, the curves and the patterns, with worked examples on Paper. Build from its numbers, never guess a timing, and judge the feel on a phone in a Release build.

## Mission

Own technical execution: ship features, fix bugs, keep the app shippable. Prefer existing Swift, SwiftUI, service, and view-model patterns. Scope the diff to the task.

## Before you commit

Run `/simplify` over the diff before every commit, and apply what it finds. `/poteto-mode` comes from the upstream pstack plugin (`pstack:poteto-mode`), which is written for Cursor. Where it names `/deslop`, use `/simplify`. Where it names `control-ui` or `control-cli`, use `verify-pillie`.

## Copy and locales

Any user-facing copy you add or change ships translated into every shipped locale in the same change. That includes strings added by model or "no UI" issues, such as preset names and subtitles. English-only is not done.

- Write the new English, then the same meaning in every `AppLanguage` catalog identifier (`en` through `zh-Hant`).
- Edit the string catalog that owns the key: `Commerce.xcstrings`, `Localizable.xcstrings`, `Notifications.xcstrings`, or a Shield catalog.
- Keep `Pillie/scripts/copy-rewrite/locked-copy.json` in sync for `en` / `de` / `it`. Keep `honest-paywall-locales.json` in sync for the other honest-paywall keys.
- The Reverse Trial runs 14 calendar days for installs from ENG-242 on, and 14 hormone-active days for older installs (`TrialDayRule`). Calendar-day installs read "14 days" and never hear that a break week pauses the trial. Active-day installs read "14 active days" from the `.active_days` variant of the same key (`TrialDayRule.copyKey`). Add or change both variants together, in every locale. Outside trial copy, active-day wording belongs to pack regimen copy (`onboarding.regimen.21_7`). Calendar-relative lines stay calendar-relative (`ends tonight`, `ends on %@`, `in 5 days`).
- Run `python3 Pillie/scripts/copy-rewrite/check-translated-copy.py` before you hand the copy change back.

## Merging

Merge a pull request only when Idriss has said to merge it, or a standing rule of his covers it. `.claude/settings.json` allows the merge commands below, so the permission check does not stop a merge that he has approved. Write the command exactly in one of these forms, as a command of its own, or the allow rule does not match.

- On a Mac: `gh pr merge <number> --squash`
- In a cloud session: `gh api -X PUT repos/idrisskone101/pillie/pulls/<number>/merge -f merge_method=squash`

### The merge gate

A hook in `.claude/settings.json` runs `Pillie/scripts/merge-gate.py` before either merge command. It checks out the PR head and runs `make swift-taste`, `make verify-flows` and `make pr-proof` against it. A red gate blocks the merge. Fix what it names. Do not edit the hook, the checkers or the allowlist to get through, and do not merge another way.

`pr-proof` reads the PR body and the diff. Run it yourself before you merge: `make pr-proof BODY=<file with the PR body> BASE=origin/<base>`. It wants:

- `## Verification`, saying how you proved the change.
- For a change under `Pillie/Pillie/Views/`, the `verify-pillie` flow you ran or a simulator screenshot, named under `## Verification`.
- For any app Swift change, `## Review`. Before you merge, start a fresh subagent that did not write the code. Give it the diff and `.agents/skills/swift-taste/SKILL.md`, and ask what breaks the twelve rules. No script checks rules 1, 6, 8 and 9, so ask about those by name. Write what it found and what you did about each finding under `## Review`.
- Gate changes (`Pillie/scripts/check-*`, `merge-gate.py`, the swift-taste allowlist and fixtures, `.github/`, `.claude/`) in a PR of their own, with no app Swift. The hook refuses to merge a gate change at all, because it would be judged by its own new rules. Open the PR and ask Idriss to merge it on github.com. Removing entries from the swift-taste allowlist is the exception: that pays debt down, so it rides with the app Swift that fixes it.
- A `Removed checks:` line with the reason when you delete or switch off a test, a flow or a lint rule.

## Worktrees

Treat `/Users/idrisskone/Developer/Pillie` as the orchestration checkout. App edits go in a feature worktree; the loop is in `pillie-ios`. Edit this checkout directly only for `AGENTS.md`, `.agents/skills`, `opencode.json`, or worktree helper scripts, unless the user asks to work on `main`.

Before a shippable merge, use the `pillie-ios` versioning reference.
