---
name: verify-pillie
description: Prove Pillie iOS behavior on the real iPhone 17 Pro simulator with scripted flows, screenshots, accessibility dumps, and launch/frame timing. Use for /poteto-mode, poteto-mode, potato mode, poteto-agent, visual QA, "does this work", "check it on the simulator", screenshots, perf checks, or any time compile-only is not enough. Works from a Linux cloud agent (Namespace Mac over HTTPS) and on a Mac.
---

# Verify Pillie

This is poteto-mode's "verify on the matching surface" step for Pillie. `make build` is not done. Done is the user path driven on the simulator, with a screenshot and an accessibility dump that show the resulting state.

The surface is the iPhone 17 Pro simulator running the Debug build of `com.idrisskone.pillie`. A Linux agent drives the Namespace Mac `pillie-ios` through the same make targets; `namespace-mac` owns Activate, auth, and cost rules.

## The loop

1. **Build and install** the commit you want to prove.
   - Linux: commit, `git push -u origin HEAD`, then `make ns-mac-qa`.
   - Mac: `make qa`.
   Done when `pillie_qa.json` says `"ready": true` and its `sha` is your HEAD. The build log stays on the Mac (`/tmp/pillie_build.log`); only errors come back.
2. **Drive with a flow.** Pick the feature's flows from [features/README.md](features/README.md), or write a scratch flow for the change you made.
   - Linux: `make ns-mac-flow FLOW=today-home` (several: `FLOW="today-home history-calendar"`, everything: `FLOW=all`, a scratch file: `FLOW=/path/to/x.flow`).
   - Mac: `make flow FLOW=today-home`.
   Done when make exits 0. It prints one `ok:` or `FAIL:` line per flow, taken from that flow's `report.json` `"ok"` field.
3. **Read the evidence** in the flow's output folder: `report.json` first, then each `NN-name.png` and its `NN-name.ax.txt` outline. Claim only what a shot shows and its outline contains.

Flow files need no push: the Linux side ships them, runs every step in one remote job, and pulls one archive back. The Mac checks out your pushed HEAD for the runner and its helpers, and refuses to run when it cannot (push first, or `NS_MAC_ALLOW_UNSYNCED=1` to run its older runner on purpose). App code needs step 1 again. `push FILE.apns` takes a repo-relative path, so the payload must be pushed too.

## Writing a flow

One step per line; `#` starts a comment. `Pillie/scripts/sim-flow.sh --help-steps` is the full list. The common shape:

```
launch
openurl pillie://debug/plus-home?lang=en     # deterministic start: Plus Home, English
wait text Today 15
tap --label Settings                         # waits up to 10s for it on screen
wait id settingsLanguageRow
shot settings                                # 1x PNG + ax JSON + outline, numbered
```

- Start every flow from a known state: `launch` plus a debug deep link, or `fresh` for a real first launch (it also empties the App Group container, where the store lives and which `simctl uninstall` keeps). [references/state-setup.md](references/state-setup.md) lists every deep link, developer-menu scenario, and defaults key.
- Put a `wait` before every `shot`, and make the wait specific to the new state. `wait text Language` after opening the language picker proves nothing, because the Settings row already says "Language". Pick a string only the new screen has, and after closing a sheet `gone` one of its strings.
- Target `id` first (`.accessibilityIdentifier`), then an exact `label` from the outline, then `text` (substring). Coordinates only from a fresh shot, in points. For a drag between two elements use `drag FROM_ID TO_ID [DX DY [S]]`, which finds both by id.
- A tap by `--id`/`--label`/`--value` waits up to 10 s for an on-screen match and taps its center. An element that exists only below the fold fails with "off screen; scroll first", so `reveal id X` before it: the runner scrolls until X sits in the middle of the screen, clear of the large title and the tab bar. Count swipes (`gesture scroll-down`) only when no element marks the spot, because the count breaks when the page changes length. Other axe steps (`swipe`, `gesture`, `type`, `button`, `key`, `sleep`, coordinate taps) run together as one `axe batch`.
- If a label matches more than once, the runner taps an on-screen Button first; add `--element-type Button` to be explicit. Some screens (the developer menu, the onboarding value-proof screen) leak their id onto every child, so `wait id` and `tap --id` still work through the runner, but raw `axe tap --id` would see several matches.
- iOS puts narrow no-break spaces in times ("8:00\u202fAM"); the outline prints them as `\u202f`. Type a plain space in the flow; the runner folds them.
- Scroll is content direction: `gesture scroll-down` reveals rows below the fold. The runner turns it into a 0.6 s swipe, because axe's preset flicks too fast for the UIKit tab panes.
- A failing step stops the flow and saves a `fail` shot. Read its outline before you guess.

Save a flow you will reuse under `flows/`, name it in the feature's doc, and run `make verify-flows`. That check fails on unknown steps, deep links the app does not handle, ids that are not in Swift source, and flows no feature doc names. CI runs it.

## Evidence

| What | Linux | Mac |
| --- | --- | --- |
| Launch shot, ax JSON, meta | `$ARTIFACTS/pillie_simulator_1x.png`, `pillie_ax.txt`, `pillie_qa.json` | `/tmp/sim_screenshot_1x.png`, `/tmp/pillie_ax.txt`, `/tmp/pillie_qa.json` |
| Flow run | `$ARTIFACTS/flows/<flow>/` | `/tmp/pillie-flow/<flow>/` |

`$ARTIFACTS` is `$PILLIE_NS_ARTIFACT_DIR` when set, else `/opt/cursor/artifacts` on Cursor, else the repo's gitignored `.qa-artifacts/`. `make ns-mac-flow` prints the exact `report.json` path. In a Claude Code cloud session, set `PILLIE_NS_ARTIFACT_DIR=$PWD/.qa-artifacts` if the environment points it at `/tmp`, so the user can open the shots.

A flow folder holds `report.json` (steps, pass/fail, ms, installed `app_sha`), `steps.jsonl`, and per shot `NN-name.png` (1x, points), `NN-name.ax.json` (raw axe), and `NN-name.ax.txt` (outline, one line per element: `Type  #id  "label"  =value  @x,y wxh`). Read the outline; open the JSON only for a detail it drops.

Check `app_sha` in `report.json` against the commit you meant to prove. Flows run whatever build is installed.

## Perf

`make ns-mac-flow FLOW=perf` (Mac: `make flow FLOW=perf`) writes:

- `perf-launch.json`: 5 warm relaunches, ms from `simctl launch` until the accessibility tree is non-empty. It is a regression signal, not a cold-start number.
- `frames.json`: the app's own frame probes (`Pillie/Pillie/Developer/TabSwitchFrameProbe.swift`) for idle, tab switching, calendar paging, and the History fold (by tap and by a scripted finger), with dropped frames and the worst gap. Its `sha` field is the checkout, not the build; trust `app_sha`.

- The frame watch: launch with `-PillieFrameWatch 1` and the app logs every second's frames and drops from launch on. Drive any screen in a flow between `log start` and `log stop`, then run `Pillie/scripts/frame-watch.py <flow folder>`. `garden-frames.flow` and `settings-reminder-sound-frames.flow` work this way. For numbers closer to a Release build, build with `PILLIE_OPTIMIZE=1 make qa` (Swift `-O`, debug links kept). A flow folder also has `steps.jsonl` with each step's end time, so `frame-watch.py --steps <flow folder>` names the step behind every gap, worst first. A step that reads the accessibility tree (`wait`, `shot`, the search before a selector tap) stalls the app by itself; those frames are reported as harness, apart from the app's. `today-frames.flow`, `history-frames.flow`, `settings-frames.flow` and `paywall-frames.flow` cover the rest of the app this way. A plain sheet opening costs 2 to 3 frames on the simulator inside UIKit's own presentation, so read a sheet against that floor.

Compare against the same flow on `main` before you claim a perf change. `Pillie/PERF_CHECKLIST.md` holds the Instruments gates that need a real device or Xcode.

Other tools in a flow: `statusbar clean`, `record start` / `record stop` (MP4), `log start` / `log stop` (app OSLog to `app.log`; `expect log TEXT` in between proves an event), `privacy grant notifications`, `push file.apns`. `appearance dark` only changes system UI; the app forces light mode (`PillieApp.swift` `.preferredColorScheme(.light)`).

## Doctor

Run this when anything looks off.

- Linux, before launch: `Pillie/scripts/namespace-mac.sh auth-check` prints `ok: Namespace auth`, `make ns-mac-check-sync` prints `ok:`, `make ns-mac-status` shows `pillie-ios`.
- After launch: `pillie_qa.json` has your SHA and `"axe": true`; the 1x PNG shows Pillie, not SpringBoard or a white launch frame.
- Mac: `make diagnose` shows Xcode 27 and an iPhone 17 Pro UDID.
- New images missing after an asset edit: `sim-qa.sh` fails when the installed `Assets.car` is older than a file in `Pillie/Pillie/Assets.xcassets`. It rebuilds when anything under `Pillie/` is uncommitted and skips only when `Pillie/` is clean at an already-built SHA, so `SKIP_BUILD=1` after an edit is the usual cause.
- Taps stop landing after the Code tab's simulator panel attaches: `xcrun simctl shutdown "$(make -s udid)"`, then `make qa` to reboot it.
- A flow stuck on a SpringBoard alert: the `fail` outline shows `Sheet` elements outside the app. Add the tap that clears it (`tap --label Allow`) to the flow.

## One-off commands

`make ns-mac-exec CMD='axe describe-ui --udid "$(make -s udid)" | head'` runs one command on the Mac. `CMD` reaches the Mac unexpanded. Each call costs about 7 s of round trip, so batch anything longer than one command into a flow. `Pillie/scripts/ax-outline.py DUMP` turns any dump into the outline.

## Measured cost (pillie-ios, HTTPS transport)

| Action | Time |
| --- | --- |
| `make ns-mac-qa` from a stopped Mac, nothing cached (first run after the volume is wiped) | 226 s |
| `make ns-mac-qa` from a stopped Mac, build cache kept on the volume | 115 s |
| `make ns-mac-qa` on a warm Mac, incremental build | 29 s |
| One `make ns-mac-exec` | about 7 s |
| `make ns-mac-flow FLOW=smoke`, 17 steps and 2 shots | 33 s on the Mac |
| A selector tap in a flow (waits until the target stops moving) | about 2 s |
| A `wait`, `expect`, or `shot` | about 1 to 1.5 s |
| `launch`, or `openurl` with its confirmation alert | about 6 to 7 s |

## Cleanup

Leave the simulator up. When your last Mac command is finished, run `make ns-mac-done`: it stops the Mac unless another session ran a command in the last 10 minutes or a job is still running. Compute bills by the minute while the Mac is up, and a restart takes about 20 s. `make ns-mac-stop` only when the user asks. Never kill by process name. Flow folders are evidence; leave them.

## Keeping the map honest

The feature map rots when the app changes. When a flow fails because the app changed on purpose, fix the flow and the feature doc in the same change. When it fails because the app broke, report the product bug and keep the flow. `/maintain-verification-skill` runs the full upkeep pass.
