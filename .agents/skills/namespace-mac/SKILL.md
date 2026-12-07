---
name: namespace-mac
description: On-demand Namespace macOS Devbox for iOS builds and simulator QA from a Linux cloud agent (Cursor or Claude Code). Use when the agent is not on macOS and must compile Pillie, boot the simulator, drive a flow, screenshot, or run focused tests.
---

# Namespace Mac

Linux cloud agents cannot run Xcode. Pillie keeps **one** Namespace Devbox named `pillie-ios` (macOS 27.x, Apple Silicon size M). Start it only for iOS verify.

This Linux VM is the agent. The Mac is a remote builder. Do not treat Idriss's MacBook or a Cursor self-hosted worker as the Devbox.

Compute is **$0.06/min** while the Mac is up. Stopped compute is free, and a restart takes about 20 s. The Makefile defaults `KEEP=1`, so the Mac stays warm between your commands. **Run `make ns-mac-done` after your last one.** It stops the Mac unless another session ran a command in the last 10 minutes or a job is still running. `make ns-mac-stop` stops it unconditionally and is user-gated. `ensure` applies idle `900s` via `DevBoxService.Update` (do not send `15m`). Idle is the backstop for a session that never said done, and each time it fires it costs 15 minutes of compute.

**What survives a stop.** Only the Devbox volume, `/Volumes/devbox` (the checkout lives there). The home folder, `/tmp`, Homebrew, and the simulators come back from the image. Remote commands set `PILLIE_DERIVED_DATA=/Volumes/devbox/cache/PillieDerivedData-pillie`, so the build cache and Swift packages survive. `axe` and ImageMagick are reinstalled on each cold start (about 25 s).

Potato / `/poteto-mode` proof loads `verify-pillie`. On Linux that skill is this loop.

## When to use

Load this when `uname` is Linux and the task needs `xcodebuild`, `simctl`, a simulator screenshot, or a focused XCTest.

Skip it on a real Mac (Idriss's laptop or an agent already running on `pillie-ios`). Use `pillie-ios` / `verify-pillie` locally there.

Do not start the Mac for Swift-only edits, copy, planning, or Linux work.

## Loop

1. **Auth.** `Pillie/scripts/namespace-mac.sh auth-check`.
   Done when: it prints `ok: Namespace auth`. If it asks for `NSC_TOKEN`, stop and tell the user to add that Cloud Agent secret (raw `nsrt_…` bearer, not a `tok_…` id).
2. **Push.** Commit and `git push -u origin HEAD`. `qa` refuses a dirty or unpushed HEAD.
   Done when: `git push` succeeded.
3. **Build.** `make ns-mac-qa`.
   Done when: `pillie_simulator_1x.png` and `pillie_qa.json` exist in the artifact dir it prints (`$PILLIE_NS_ARTIFACT_DIR`, else `/opt/cursor/artifacts` on Cursor, else `.qa-artifacts/`). The Mac stays up for step 4.
4. **Drive.** `make ns-mac-flow FLOW=<name>` runs a `verify-pillie` flow in one remote job and pulls its folder back. Custom compile or test: `make ns-mac-verify CMD='make test TESTS=ClassName'`. One command: `make ns-mac-exec CMD='…'` (about 7 s per call).

`make ns-mac-screenshot` and `make ns-mac-verify` with no `CMD` are the same as `make ns-mac-qa`.

5. **Done.** `make ns-mac-done` once you have the proof you need.
   Done when: it prints `ok: stopped pillie-ios`, or says who is still using the Mac.

Run `make ns-mac-stop` only when the user says to stop, shut down, or tear down the Mac.

Details and failure table: [verify-loop.md](references/verify-loop.md). Connect fallback: [connect.md](references/connect.md).

**No SSH (Claude Code cloud sandbox).** Outbound port 22 is blocked there, even on Full network access. `namespace-mac.sh` probes port 22 and falls back to HTTPS by itself, so `make ns-mac-qa` and the other targets work unchanged. Streamed jobs poll every `NS_MAC_POLL` seconds (5 by default, 0.5 for flows). Set `NS_MAC_TRANSPORT=ssh|https` to force one. A one-off command:

```bash
python3 Pillie/scripts/namespace-mac-api.py exec -- /bin/bash -lc 'sw_vers; xcodebuild -version'
```

`exec` calls `CommandService.RunCommandSync` and exits with the remote exit code. `exec --stream` runs the job detached and tails its log, because one RPC kills its process group when it returns. `download REMOTE LOCAL` pulls a file. Commands start with an empty `PATH`, so the helper sets one.

**Long builds over HTTPS.** Idle stop only counts SSH connections, sessions from the last 15 minutes, and files under `$NAMESPACE_DEVBOX_TASKS_DIR` (`/var/run/devbox/tasks`). HTTPS commands count as none of these. Each `exec --stream` job holds an `nsx-*` marker there, so the Mac stays up for the whole job. On the Mac, the job is killed at `NS_MAC_EXEC_TIMEOUT` seconds (default 5400), which also drops the marker. That is the cost ceiling if the agent goes away. Ctrl-C kills the remote job. The next launch clears markers from dead jobs or earlier boots. Leave the 900s idle timeout alone.

## Rules

- One Devbox only: `pillie-ios` (id `2jr7kuslpli14`, site `iad`). Do not create another.
- Do not start Idriss's MacBook. Do not pick a Cursor self-hosted worker for iOS verify.
- Do not use the `devbox` CLI, `nsc ssh`, `nsc proxy`, `nsc extend`, Expire, or `devbox configure-ssh`.
- Do not print `NSC_TOKEN`, token files, or SSH private keys.
- `make build` on Linux is the wrong tool. Use `make ns-mac-qa`.
- Finish with `make ns-mac-done`. Do not `make ns-mac-stop` unless the user asked. `KEEP=0` auto-stops a one-shot this session started.
- Size stays `M`. `PILLIE_BUILD_JOBS=6` is fine. DerivedData stays `/Volumes/devbox/cache/PillieDerivedData-pillie`.

## Auth

`NSC_TOKEN` is a raw bearer. `hydrate-auth` writes `{"bearer_token":"<NSC_TOKEN>"}` to `NSC_TOKEN_FILE`. If `NSC_TOKEN` is set, it overwrites a snapshot-baked `token.json`. `environment.json` `start` hydrates on every pod.

This token can `Activate` / `GetSSHConfig` / native SSH. It cannot `nsc ssh` or `devbox exec`.

## Targets

- `make ns-mac-qa` — check-sync, start, sync, ensure axe/magick, boot, build-and-run, wait for UI, 1x PNG, axe dump
- `make ns-mac-flow FLOW=…` — ship flow files, run them in one job, pull `flows/<name>/` back
- `make ns-mac-verify` — same as qa when `CMD` is empty
- `make ns-mac-screenshot` — same as qa
- `make ns-mac-check-sync` — dirty / unpushed HEAD fails here, before Activate
- `make ns-mac-ensure-tools` — install axe and ImageMagick on the Mac if they are missing
- `make ns-mac-status` / `make ns-mac-start` / `make ns-mac-done` / `make ns-mac-stop`
- `make ns-mac-sync` / `make ns-mac-diagnose` / `make ns-mac-exec CMD='…'`
- `SKIP_BUILD=1 make ns-mac-qa` — relaunch + recapture
- `KEEP=0 make ns-mac-qa` — stop after this command if this session started it

Script `--help` is the flag source of truth: `Pillie/scripts/namespace-mac.sh`.
