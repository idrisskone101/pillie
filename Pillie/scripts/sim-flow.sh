#!/usr/bin/env bash
# sim-flow.sh — Run one QA flow against the booted iPhone 17 Pro in one process.
# Usage:
#   Pillie/scripts/sim-flow.sh FLOW_FILE [OUT_DIR]
#   Pillie/scripts/sim-flow.sh --help-steps
#
# Runs on the Mac (laptop or pillie-ios). Linux agents call it through
# `make ns-mac-flow FLOW=…`, which ships the flow file and pulls OUT_DIR back.
# Writes OUT_DIR/NN-<name>.png (1x), NN-<name>.ax.json, NN-<name>.ax.txt
# (outline), steps.jsonl, and report.json. Exit 0 only if every step passed.
#
# Flow file: one step per line, `#` comments. Consecutive axe interaction lines
# (swipe, gesture, touch, type, button, key, sleep, coordinate taps) run as one
# `axe batch`. A tap by --id/--label/--value waits (up to FLOW_WAIT s) for an
# on-screen match in describe-ui and taps its center, so no sleeps are needed.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(cd "$PROJECT_DIR/.." && pwd)"
. "$SCRIPT_DIR/xcode-env.sh"
pillie_select_developer_dir

BUNDLE_ID="com.idrisskone.pillie"
WAIT="${FLOW_WAIT:-10}"
SCALE="${SCALE:-33.33%}"
OUTLINE="$SCRIPT_DIR/ax-outline.py"

help_steps() {
  cat <<'EOF'
Flow steps (one per line):

  launch [ARGS...]          terminate, launch with ARGS (e.g. -AppleLanguages "(it)"), wait for UI
  fresh                     wipe app data, App Group, keychain, spawned defaults; reinstall
  defaults KEY TYPE VALUE   write app defaults (TYPE: -bool -int -string -float), before `launch`
  openurl URL               open a URL or deep link in the simulator
  wait id|label|text X [S]  poll the ax tree until X appears (default 10s)
  gone id|label|text X [S]  poll until X is gone
  expect id|label|text X    fail unless X is on screen now
  expect-not id|label|text X
  expect log TEXT           fail unless app.log gains TEXT within 5s (after `log start`)
  shot NAME                 1x PNG + ax dump + outline, numbered in run order
  appearance light|dark     simctl ui appearance
  statusbar clean|clear     9:41 full-battery status bar, or clear the override
  privacy grant|revoke|reset SERVICE   simctl privacy for this app (notifications, photos, …)
  push FILE.apns            simctl push FILE to this app
  record start|stop         axe record-video to NN-record.mp4 (keep flows short)
  log start|stop            app OSLog (subsystem com.idrisskone.pillie) to app.log
  perf-launch N             N cold launches, ms from `simctl launch` to first settled ax tree
  frames WORKLOAD           Pillie/scripts/measure-frames.sh WORKLOAD (idle|tabs|calendar|week|fold|all|homescroll|gardenscroll|shake)
  note TEXT                 record a note in the report
  reveal id|label|value X   scroll the page until X sits in the middle band of the screen, clear
                            of the large title and the tab bar, so a tap on it lands
  drag FROM_ID TO_ID [DX DY [S]]   press on one element, move over S seconds (default 1) to
                            another's center moved by DX, DY points, and lift
  tap … / swipe … / gesture … / touch … / type … / button … / key … / sleep N
                            axe batch steps, same syntax as `axe batch --step`

A failing step stops the flow, takes a `fail` shot, and exits 1.
EOF
}

usage() {
  sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'
}

case "${1:-}" in
  ""|-h|--help) usage; exit 0 ;;
  --help-steps) help_steps; exit 0 ;;
esac

FLOW="$1"
NAME="$(basename "$FLOW" .flow)"
OUT="${2:-/tmp/pillie-flow/$NAME}"
[[ -f "$FLOW" ]] || { echo "error: missing flow $FLOW" >&2; exit 2; }
"$SCRIPT_DIR/ensure-qa-tools.sh" >/dev/null
rm -rf "$OUT"
mkdir -p "$OUT"

UDID="$(pillie_default_simulator_udid)"
DERIVED_DATA="$(pillie_derived_data_for_repo_root "$REPO_ROOT")"
APP_PATH="${PILLIE_APP_PATH:-$DERIVED_DATA/Build/Products/Debug-iphonesimulator/Pillie.app}"
BUILT_SHA="$(cat "$DERIVED_DATA/.pillie-qa-sha" 2>/dev/null || echo unknown)"
pillie_boot_simulator "$UDID" >/dev/null

SEQ=0
BATCH="$OUT/.batch"
: >"$BATCH"
STEPS="$OUT/steps.jsonl"
: >"$STEPS"
FLOW_OK=1
FAILED_LINE=""
RECORD_PID=""
LOG_PID=""
T0="$(python3 -c 'import time; print(time.time())')"

now_ms() { python3 -c 'import time; print(int(time.time()*1000))'; }

# tokens LINE -> NUL-separated words. shlex, not eval: a flow line is data, `&`
# in a URL stays literal, and `#` starts a comment only outside quotes.
tokens() {
  python3 -c 'import shlex, sys; sys.stdout.write("".join(t + "\0" for t in shlex.split(sys.argv[1], comments=True)))' "$1"
}

record_step() {
  # record_step LINE OK MS [ARTIFACT] [DETAIL] [TAP_MS]
  # TAP_MS is how long before the step's end a selector tap stopped reading the accessibility tree and touched.
  # STEP_END_MS, when set, is the clock reading MS was taken from, so the row's end matches it.
  python3 - "$STEPS" "$@" <<'PY'
import json, os, sys, time
path, line, ok, ms = sys.argv[1:5]
art = sys.argv[5] if len(sys.argv) > 5 else ""
detail = sys.argv[6] if len(sys.argv) > 6 else ""
row = {"step": line, "ok": ok == "1", "ms": int(ms), "end": round(int(os.environ.get("STEP_END_MS") or time.time() * 1000) / 1000, 3)}
if art:
    row["artifact"] = art
if detail:
    row["detail"] = detail
if len(sys.argv) > 7:
    row["tap_ms"] = int(sys.argv[7])
with open(path, "a", encoding="utf-8") as fh:
    fh.write(json.dumps(row, ensure_ascii=False) + "\n")
PY
}

dump() {
  axe describe-ui --udid "$UDID" >"$1" 2>/dev/null
}

present() {
  # present KIND VALUE -> 0 on screen, 1 absent from a Pillie tree, 2 no usable tree
  # (axe failed, or SpringBoard/an alert owns the screen). Only 1 proves absence.
  local file="$OUT/.probe.json" rc=0
  dump "$file" || return 2
  "$OUTLINE" "$file" --has "$1" "$2" && return 0
  "$OUTLINE" "$file" --has root Pillie || return 2
  return 1
}

check_selector() {
  # check_selector KIND VALUE [SECONDS]
  [[ "$1" =~ ^(id|label|text)$ ]] || { echo "kind must be id, label, or text (got '$1')"; return 2; }
  [[ -n "${2:-}" ]] || { echo "missing value to match"; return 2; }
  [[ -z "${3:-}" || "$3" =~ ^[0-9]+$ ]] || { echo "seconds must be a whole number (got '$3'); quote multi-word text"; return 2; }
}

expect_log() {
  # The log stream trails the app a little, so look for up to 5s.
  [[ -n "$1" ]] || { echo "missing text to match"; return 2; }
  [[ -n "$LOG_PID" ]] || { echo "no app.log; run \`log start\` first"; return 2; }
  local deadline=$((SECONDS + 5))
  until grep -qF -- "$1" "$OUT/app.log"; do
    (( SECONDS < deadline )) || { echo "app.log has no '$1'"; return 1; }
    sleep 0.25
  done
}

poll_for() {
  # poll_for want|gone KIND VALUE SECONDS
  local mode="$1" kind="$2" value="$3" secs="$4" rc
  check_selector "$kind" "$value" "$secs" || return 2
  local deadline=$((SECONDS + secs))
  while :; do
    rc=0
    present "$kind" "$value" || rc=$?
    [[ "$mode" == want && $rc == 0 ]] && return 0
    [[ "$mode" == gone && $rc == 1 ]] && return 0
    (( SECONDS >= deadline )) && return 1
    sleep 0.25
  done
}

settle() {
  # Wait until the ax tree has content and stops changing. An animating screen
  # never repeats its size, so after 8s any non-empty tree counts as settled.
  local last="" cur="" stable=0 start=$SECONDS deadline=$((SECONDS + ${1:-20}))
  while (( SECONDS < deadline )); do
    if dump "$OUT/.probe.json"; then
      cur="$(wc -c <"$OUT/.probe.json" | tr -d ' ')"
      if (( cur > 400 )) && [[ "$cur" == "$last" ]]; then
        stable=$((stable + 1))
        (( stable >= 2 )) && return 0
      else
        stable=0
      fi
      (( cur > 400 && SECONDS - start >= 8 )) && return 0
      last="$cur"
    fi
    sleep 0.25
  done
  return 1
}

shot() {
  SEQ=$((SEQ + 1))
  local base
  base="$(printf '%02d-%s' "$SEQ" "$1")"
  xcrun simctl io "$UDID" screenshot "$OUT/.full.png" >/dev/null 2>&1 || { echo "screenshot failed"; return 1; }
  magick "$OUT/.full.png" -resize "$SCALE" "$OUT/$base.png" || { echo "resize failed"; return 1; }
  dump "$OUT/$base.ax.json" || true
  "$OUTLINE" "$OUT/$base.ax.json" >"$OUT/$base.ax.txt" 2>/dev/null || true
  LAST_ARTIFACT="$base.png"
}

# Selector taps resolve here, not in axe: poll describe-ui until the element is
# on screen, then tap its center. This folds iOS narrow spaces ("8:00\u202fAM")
# and refuses off-screen rows, which axe would "tap" without effect.
select_tap() {
  local line="$1" kind="" value="" etype="" xy t
  local toks=()
  while IFS= read -r -d '' tok; do toks+=("$tok"); done < <(tokens "$line")
  local i
  for ((i = 1; i < ${#toks[@]}; i++)); do
    case "${toks[$i]}" in
      --id|--label|--value) kind="${toks[$i]#--}"; value="${toks[$((i + 1))]:-}" ;;
      --element-type) etype="${toks[$((i + 1))]:-}" ;;
    esac
  done
  t="$(now_ms)"
  if [[ -z "$value" ]]; then
    record_step "$line" 0 0 "" "--$kind needs a value"
    echo "FAIL $line: --$kind needs a value"
    return 1
  fi
  local deadline=$((SECONDS + WAIT)) last=""
  while :; do
    xy=""
    if dump "$OUT/.probe.json"; then
      if [[ -n "$etype" ]]; then
        xy="$("$OUTLINE" "$OUT/.probe.json" --center "$kind" "$value" --type "$etype")" || xy=""
      else
        xy="$("$OUTLINE" "$OUT/.probe.json" --center "$kind" "$value")" || xy=""
      fi
    fi
    # Same spot twice in a row: a sheet sliding in has stopped moving.
    [[ -n "$xy" && "$xy" == "$last" ]] && break
    last="$xy"
    if (( SECONDS >= deadline )); then
      local why="no on-screen element with $kind '$value'"
      "$OUTLINE" "$OUT/.probe.json" --has "$kind" "$value" 2>/dev/null && why="$kind '$value' exists but is off screen; scroll first"
      record_step "$line" 0 $(( $(now_ms) - t )) "" "$why"
      echo "FAIL $line: $why"
      return 1
    fi
    sleep 0.25
  done
  local touched
  touched="$(now_ms)"
  if ! axe tap --udid "$UDID" -x "${xy% *}" -y "${xy#* }" >/dev/null 2>&1; then
    record_step "$line" 0 $(( $(now_ms) - t )) "" "axe tap at $xy failed"
    echo "FAIL $line: axe tap at $xy failed"
    return 1
  fi
  local ended; ended="$(now_ms)"
  STEP_END_MS="$ended" record_step "$line" 1 $(( ended - t )) "" "at $xy" $(( ended - touched ))
  echo "ok   $line @ $xy ($(( ended - t ))ms)"
}

flush_batch() {
  [[ -s "$BATCH" ]] || return 0
  local t rc=0 err
  t="$(now_ms)"
  # perStep: a tap that opens or closes a sheet changes the tree the next step searches.
  err="$(axe batch --udid "$UDID" --ax-cache perStep --wait-timeout "$WAIT" --file "$BATCH" 2>&1 >/dev/null)" || rc=$?
  local steps
  steps="$(paste -sd ';' "$BATCH")"
  : >"$BATCH"
  if (( rc != 0 )); then
    record_step "batch: $steps" 0 $(( $(now_ms) - t )) "" "$(printf '%s' "$err" | tail -3 | tr '\n' ' ')"
    echo "FAIL batch: $steps $(printf '%s' "$err" | tail -3 | tr '\n' ' ')"
    return 1
  fi
  local ended; ended="$(now_ms)"
  STEP_END_MS="$ended" record_step "batch: $steps" 1 $(( ended - t ))
  echo "ok   batch: $steps ($(( ended - t ))ms)"
}

launch_app() {
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
  xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE_ID" "$@" >/dev/null || return 1
  settle 30
}

perf_launch() {
  local n="$1" i t samples=()
  for ((i = 1; i <= n; i++)); do
    xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
    sleep 1
    t="$(now_ms)"
    xcrun simctl launch "$UDID" "$BUNDLE_ID" >/dev/null || { echo "launch $i failed"; return 1; }
    until dump "$OUT/.probe.json" && (( $(wc -c <"$OUT/.probe.json") > 400 )); do
      (( $(now_ms) - t > 30000 )) && { echo "launch $i: no UI after 30s"; return 1; }
      sleep 0.05
    done
    samples+=($(( $(now_ms) - t )))
  done
  python3 - "$OUT/perf-launch.json" "${samples[@]}" <<'PY'
import json, statistics, sys
path, *vals = sys.argv[1:]
ms = sorted(int(v) for v in vals)
out = {"what": "terminate, then simctl launch until the ax tree is non-empty (ms; warm caches; includes one axe poll)",
       "samples_ms": ms, "median_ms": int(statistics.median(ms)), "max_ms": ms[-1]}
json.dump(out, open(path, "w"), indent=2)
print(json.dumps(out))
PY
}

# A slow swipe between two elements found by id, for drags that carry something (the garden's can).
drag_between() {
  local from to
  dump "$OUT/.probe.json" || { echo "no ax tree"; return 1; }
  from="$("$OUTLINE" "$OUT/.probe.json" --center id "$1")" || { echo "no on-screen element with id '$1'"; return 1; }
  to="$("$OUTLINE" "$OUT/.probe.json" --center id "$2")" || { echo "no on-screen element with id '$2'"; return 1; }
  local x=$(( ${to% *} + ${3:-0} )) y=$(( ${to#* } + ${4:-0} ))
  axe swipe --udid "$UDID" --start-x "${from% *}" --start-y "${from#* }" --end-x "$x" --end-y "$y" --duration "${5:-1}"
}

# Scrolls until the element's center is in the middle band. A counted number of swipes breaks
# when rows are added or removed above the target; this reads where the target is each time.
reveal() {
  local kind="$1" value="$2" xy y from to try
  case "$kind" in
    id|label|value) ;;
    *) echo "reveal takes id, label or value, got '$kind'"; return 2 ;;
  esac
  for try in 1 2 3 4 5 6 7 8; do
    dump "$OUT/.probe.json" || { echo "no ax tree"; return 1; }
    if xy="$("$OUTLINE" "$OUT/.probe.json" --center "$kind" "$value")"; then
      y="${xy#* }"
      (( y >= 240 && y <= 620 )) && return 0
      # Bring the center to y 450, at most one screenful a pass.
      if (( y > 620 )); then
        from=650; to=$(( 650 - (y - 450 > 400 ? 400 : y - 450) ))
      else
        from=250; to=$(( 250 + (450 - y > 400 ? 400 : 450 - y) ))
      fi
    else
      from=650; to=250
    fi
    axe swipe --udid "$UDID" --start-x 200 --start-y "$from" --end-x 200 --end-y "$to" --duration 0.6 >/dev/null || return 1
    sleep 1
  done
  echo "$kind '$value' did not reach the middle of the screen in 8 scrolls"
  return 1
}

run_pseudo() {
  local verb="$1" need=0
  shift
  # set -u would kill the runner on a missing $1 before any report is written.
  case "$verb" in
    shot|appearance|statusbar|openurl|push|record|log|expect|expect-not) need=1 ;;
    privacy|drag|reveal) need=2 ;;
  esac
  (( $# >= need )) || { echo "$verb needs $need argument(s), got $#"; return 2; }
  case "$verb" in
    launch) launch_app "$@" ;;
    fresh)
      [[ -d "$APP_PATH" ]] || { echo "no built app at $APP_PATH; run make qa first"; return 1; }
      # The store and shared defaults live in the App Group container, which
      # outlives `simctl uninstall`. Empty it so this is a real first launch.
      xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
      local group
      while IFS=$'\t' read -r _ group; do
        [[ -d "$group" ]] && find "$group" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
      done < <(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" groups 2>/dev/null || true)
      # TrialGrantStore uses the keychain, which also outlives uninstall.
      xcrun simctl keychain "$UDID" reset >/dev/null 2>&1 || true
      xcrun simctl uninstall "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
      # `simctl spawn defaults write` (measure-frames.sh seeds onboardingStep)
      # lands in a device-wide domain that uninstall keeps and the app still reads.
      xcrun simctl spawn "$UDID" defaults delete "$BUNDLE_ID" >/dev/null 2>&1 || true
      xcrun simctl install "$UDID" "$APP_PATH" || return 1
      ;;
    defaults) xcrun simctl spawn "$UDID" defaults write "$BUNDLE_ID" "$@" ;;
    openurl)
      xcrun simctl openurl "$UDID" "$1" || return 1
      # Safari-style "Open in “Pillie”?" confirmation on every simctl openurl.
      # The tap can land while the alert is still animating in, so retry until it is gone.
      local tries=0
      while poll_for want text "Open in “Pillie”?" 3 && (( tries < 3 )); do
        sleep 0.5
        axe tap --udid "$UDID" --label Open --element-type Button --wait-timeout 3 >/dev/null 2>&1 || true
        tries=$((tries + 1))
        poll_for gone text "Open in “Pillie”?" 2 && break
      done
      ! present text "Open in “Pillie”?" || { echo "openurl confirmation stuck"; return 1; }
      settle 10 || true
      ;;
    wait) poll_for want "${1:-}" "${2:-}" "${3:-$WAIT}" ;;
    gone) poll_for gone "${1:-}" "${2:-}" "${3:-$WAIT}" ;;
    expect)
      if [[ "$1" == log ]]; then expect_log "${2:-}"; return; fi
      check_selector "$1" "${2:-}" && present "$1" "$2"
      ;;
    expect-not)
      check_selector "$1" "${2:-}" || return 2
      local r=0
      present "$1" "$2" || r=$?
      (( r == 1 )) || { echo "not provably absent (present or no Pillie tree)"; return 1; }
      ;;
    shot) shot "$1" ;;
    appearance) xcrun simctl ui "$UDID" appearance "$1" ;;
    statusbar)
      if [[ "$1" == clear ]]; then
        xcrun simctl status_bar "$UDID" clear
      else
        xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged \
          --batteryLevel 100 --cellularBars 4 --wifiBars 3
      fi
      ;;
    privacy) xcrun simctl privacy "$UDID" "$1" "$2" "$BUNDLE_ID" ;;
    push) xcrun simctl push "$UDID" "$BUNDLE_ID" "$REPO_ROOT/${1#/}" ;;  # repo-relative, pushed
    record)
      if [[ "$1" == start ]]; then
        SEQ=$((SEQ + 1))
        axe record-video --udid "$UDID" --fps 10 --scale 0.5 \
          --output "$OUT/$(printf '%02d' "$SEQ")-record.mp4" >/dev/null 2>&1 &
        RECORD_PID=$!
        sleep 1
      elif [[ -n "$RECORD_PID" ]]; then
        kill -INT "$RECORD_PID" 2>/dev/null || true
        wait "$RECORD_PID" 2>/dev/null || true
        RECORD_PID=""
      fi
      ;;
    log)
      if [[ "$1" == start ]]; then
        xcrun simctl spawn "$UDID" log stream --style compact \
          --predicate "subsystem == \"$BUNDLE_ID\"" --level debug >"$OUT/app.log" 2>&1 &
        LOG_PID=$!
      elif [[ -n "$LOG_PID" ]]; then
        kill "$LOG_PID" 2>/dev/null || true
        wait "$LOG_PID" 2>/dev/null || true
        LOG_PID=""
      fi
      ;;
    perf-launch) perf_launch "${1:-3}" ;;
    frames)
      rm -f /tmp/pillie_frames.json
      "$SCRIPT_DIR/measure-frames.sh" "${1:-all}" >"$OUT/frames.log" 2>&1 || { tail -5 "$OUT/frames.log"; return 1; }
      cp /tmp/pillie_frames.json "$OUT/frames.json" || return 1
      cat "$OUT/frames.json"
      ;;
    note) : ;;
    reveal) reveal "$@" ;;
    drag) drag_between "$@" ;;
    *) echo "unknown step: $verb"; return 2 ;;
  esac
}

cleanup() {
  # Wait for the recorder to finish writing, or a failed flow leaves a truncated mp4.
  if [[ -n "$RECORD_PID" ]]; then
    kill -INT "$RECORD_PID" 2>/dev/null || true
    wait "$RECORD_PID" 2>/dev/null || true
  fi
  if [[ -n "$LOG_PID" ]]; then
    kill "$LOG_PID" 2>/dev/null || true
    wait "$LOG_PID" 2>/dev/null || true
  fi
  rm -f "$OUT/.probe.json" "$OUT/.full.png" "$OUT/.step.log" "$BATCH"
}
trap cleanup EXIT

echo "▸ sim-flow $NAME udid=$UDID app=${BUILT_SHA:0:12} out=$OUT"
while IFS= read -r raw || [[ -n "$raw" ]]; do
  # Re-join the tokens: drops comments (outside quotes) and trims. A line shlex
  # cannot parse (an unbalanced quote) fails the flow instead of vanishing.
  if ! line="$(python3 -c 'import shlex, sys; print(shlex.join(shlex.split(sys.argv[1], comments=True)))' "$raw" 2>&1)"; then
    record_step "$raw" 0 0 "" "cannot parse: $(printf '%s' "$line" | tail -1)"
    echo "FAIL cannot parse: $raw"
    FLOW_OK=0
    FAILED_LINE="$raw"
    break
  fi
  [[ -z "$line" ]] && continue
  # axe's scroll presets flick too fast for the UIKit-hosted tab panes; a 0.6s
  # swipe scrolls them (proven on Settings).
  case "$line" in
    "gesture scroll-down") line="swipe --start-x 200 --start-y 650 --end-x 200 --end-y 250 --duration 0.6" ;;
    "gesture scroll-up") line="swipe --start-x 200 --start-y 250 --end-x 200 --end-y 650 --duration 0.6" ;;
  esac
  verb="${line%% *}"
  case "$verb" in
    tap|swipe|gesture|touch|type|button|key|key-sequence|key-combo|sleep)
      if [[ "$verb" == tap && "$line" =~ --(id|label|value)[[:space:]] ]]; then
        flush_batch && select_tap "$line" || { FLOW_OK=0; FAILED_LINE="$line"; break; }
        continue
      fi
      printf '%s\n' "$line" >>"$BATCH"
      continue
      ;;
  esac
  if ! flush_batch; then
    FLOW_OK=0
    FAILED_LINE="$(tail -1 "$STEPS")"
    break
  fi
  LAST_ARTIFACT=""
  t="$(now_ms)"
  rc=0
  args=()
  while IFS= read -r -d '' tok; do args+=("$tok"); done < <(tokens "$line")
  set -- "${args[@]:1}"
  run_pseudo "$verb" "$@" >"$OUT/.step.log" 2>&1 || rc=$?
  out="$(cat "$OUT/.step.log")"
  ms=$(( $(now_ms) - t ))
  if (( rc == 0 )); then
    record_step "$line" 1 "$ms" "$LAST_ARTIFACT" "$(printf '%s' "$out" | tail -1)"
    echo "ok   $line (${ms}ms)"
  else
    record_step "$line" 0 "$ms" "$LAST_ARTIFACT" "$(printf '%s' "$out" | tail -3 | tr '\n' ' ')"
    echo "FAIL $line (${ms}ms) $out"
    FLOW_OK=0
    FAILED_LINE="$line"
    break
  fi
done <"$FLOW"

if (( FLOW_OK == 1 )) && ! flush_batch; then
  FLOW_OK=0
  FAILED_LINE="$(tail -1 "$STEPS")"
fi
if (( FLOW_OK == 0 )); then
  shot fail || true
  echo "FAIL $FAILED_LINE"
fi

python3 - "$OUT" "$NAME" "$UDID" "$BUILT_SHA" "$FLOW_OK" "$T0" <<'PY'
import json, os, sys, time
out, name, udid, sha, ok, t0 = sys.argv[1:]
steps = [json.loads(l) for l in open(os.path.join(out, "steps.jsonl"), encoding="utf-8") if l.strip()]
report = {"flow": name, "ok": ok == "1", "udid": udid, "app_sha": sha,
          "duration_s": round(time.time() - float(t0), 1),
          "shots": sorted(f for f in os.listdir(out) if f.endswith(".png") and not f.startswith(".")),
          "steps": steps}
json.dump(report, open(os.path.join(out, "report.json"), "w"), indent=2, ensure_ascii=False)
print(f"{'ok' if report['ok'] else 'FAIL'}: flow {name} {len(steps)} steps {report['duration_s']}s -> {out}")
PY
(( FLOW_OK == 1 ))
