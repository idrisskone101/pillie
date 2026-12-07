#!/usr/bin/env bash
# namespace-mac.sh — On-demand Namespace macOS Devbox for iOS verify.
# Usage:
#   Pillie/scripts/namespace-mac.sh install-cli
#   Pillie/scripts/namespace-mac.sh hydrate-auth
#   Pillie/scripts/namespace-mac.sh auth-check
#   Pillie/scripts/namespace-mac.sh status
#   Pillie/scripts/namespace-mac.sh ensure
#   Pillie/scripts/namespace-mac.sh start
#   Pillie/scripts/namespace-mac.sh stop
#   Pillie/scripts/namespace-mac.sh done
#   Pillie/scripts/namespace-mac.sh exec -- <command...>
#   Pillie/scripts/namespace-mac.sh check-sync [ref]
#   Pillie/scripts/namespace-mac.sh sync [ref]
#   Pillie/scripts/namespace-mac.sh diagnose
#   Pillie/scripts/namespace-mac.sh ensure-tools
#   Pillie/scripts/namespace-mac.sh qa
#   Pillie/scripts/namespace-mac.sh screenshot
#   Pillie/scripts/namespace-mac.sh verify -- <command...>
#   Pillie/scripts/namespace-mac.sh flow FLOW_FILE...
#
# Linux Cloud Agents stay on Linux. Exec is native SSH (GetSSHConfig) when
# port 22 is reachable, else HTTPS (CommandService via namespace-mac-api.py
# exec). NS_MAC_TRANSPORT=ssh|https forces one. Never `devbox exec`,
# `nsc ssh`, or `nsc proxy`. Prefer `qa` for iOS
# proof. `verify` with no command is `qa`. For a custom remote job,
# `verify -- make test TESTS=Class`. KEEP=1 / NS_MAC_KEEP=1 is the default,
# so the Mac stays warm between commands. Run `done` after the last one: it
# stops the Mac unless another session or job is using it. `stop` is
# unconditional and user-gated. Never Expire.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="${PILLIE_NS_REPO_ROOT:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
API="$SCRIPT_DIR/namespace-mac-api.py"

DEVBOX_NAME="${PILLIE_NS_DEVBOX_NAME:-pillie-ios}"
REMOTE_DIR="${PILLIE_NS_REMOTE_DIR:-/Users/runner/workspaces/pillie}"
SSH_DIR="${PILLIE_NS_SSH_DIR:-$HOME/.namespace/ssh}"
SSH_HOST="${PILLIE_NS_SSH_HOST:-pillie-ios}"
SSH_CONFIG="$SSH_DIR/${SSH_HOST}.config"
# Cursor shows /opt/cursor/artifacts. Elsewhere (Claude Code cloud) the repo's
# gitignored .qa-artifacts is the folder the user can open.
if [[ -z "${PILLIE_NS_ARTIFACT_DIR:-}" && -d /opt/cursor ]]; then
  PILLIE_NS_ARTIFACT_DIR=/opt/cursor/artifacts
fi
ARTIFACT_DIR="${PILLIE_NS_ARTIFACT_DIR:-$REPO_ROOT/.qa-artifacts}"
TOKEN_PATH="${NSC_TOKEN_FILE:-$HOME/.config/ns/token.json}"
# Only the Devbox volume survives a stop. Home, /tmp and Homebrew come back
# from the image, so build output lives on the volume.
REMOTE_VOLUME="${PILLIE_NS_REMOTE_VOLUME:-/Volumes/devbox}"
LEASE_DIR=/tmp/pillie-ns-leases
# Cloud containers share a hostname, so each checkout mints its own id.
client_id() {
  local file="$SSH_DIR/client-id"
  if [[ ! -s "$file" ]]; then
    mkdir -p "$SSH_DIR"
    printf '%s-%s\n' "$(hostname)" "$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')" >"$file"
  fi
  cat "$file"
}
CLIENT="$(printf '%s' "${PILLIE_NS_CLIENT:-$(client_id)}" | tr -c '[:alnum:]_.-' '-')"

export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"

usage() {
  sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'
}

need_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "error: missing $1. Run: $0 install-cli" >&2
    exit 1
  fi
}

keep_requested() {
  [[ "${NS_MAC_KEEP:-${KEEP:-1}}" == "1" ]]
}

install_cli() {
  if ! command -v nsc >/dev/null 2>&1; then
    curl -fsSL https://get.namespace.so/cloud/install.sh | sh
  fi
  export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
  command -v nsc >/dev/null 2>&1 || {
    echo "error: nsc did not install onto PATH" >&2
    exit 1
  }
  command -v curl >/dev/null 2>&1 || {
    echo "error: curl is required for DevBoxService RPCs" >&2
    exit 1
  }
  echo "ok: nsc $(nsc version 2>/dev/null | head -1)"
  echo "ok: skipping the devbox CLI (this Cloud Agent token cannot log it in)"
}

write_token_file() {
  local dest="$1"
  local raw="$2"
  mkdir -p "$(dirname "$dest")"
  if [[ "$raw" == \{* ]]; then
    printf '%s\n' "$raw" >"$dest"
  else
    python3 - "$dest" "$raw" <<'PY'
import json, sys
path, token = sys.argv[1], sys.argv[2]
with open(path, "w", encoding="utf-8") as fh:
    json.dump({"bearer_token": token}, fh)
    fh.write("\n")
PY
  fi
  chmod 600 "$dest"
  export NSC_TOKEN_FILE="$dest"
}

hydrate_auth() {
  mkdir -p "$(dirname "$TOKEN_PATH")"
  local dest="${NSC_TOKEN_FILE:-$TOKEN_PATH}"
  local raw="${NSC_TOKEN:-${NAMESPACE_TOKEN:-}}"
  # Cloud Agent secrets are injected per pod. A snapshot-baked token.json
  # must not win over a rotated NSC_TOKEN.
  if [[ -n "$raw" ]]; then
    if [[ "$raw" == tok_* || ${#raw} -lt 80 ]]; then
      echo "error: NSC_TOKEN looks like a Namespace token id, not the bearer token. Paste the long secret value, not tok_…" >&2
      return 1
    fi
    write_token_file "$dest" "$raw"
    echo "ok: wrote Namespace token file from NSC_TOKEN"
    return 0
  fi
  if [[ -f "$dest" ]]; then
    export NSC_TOKEN_FILE="$dest"
    echo "ok: using NSC_TOKEN_FILE"
    return 0
  fi
  if [[ -f "$HOME/.config/ns/token.json" ]]; then
    export NSC_TOKEN_FILE="$HOME/.config/ns/token.json"
    echo "ok: using existing Namespace login"
    return 0
  fi
  echo "missing: NSC_TOKEN (Cursor Cloud Agent secret). iOS verify on Namespace cannot start." >&2
  return 0
}

auth_check() {
  need_cmd nsc
  need_cmd curl
  hydrate_auth
  if [[ ! -f "${NSC_TOKEN_FILE:-$TOKEN_PATH}" ]]; then
    echo "error: not logged into Namespace. Add the NSC_TOKEN Cloud Agent secret." >&2
    exit 1
  fi
  if ! nsc auth check-login >/dev/null 2>&1; then
    echo "error: nsc auth check-login failed. Add the NSC_TOKEN Cloud Agent secret." >&2
    exit 1
  fi
}

api() {
  python3 "$API" "$@"
}

is_running() {
  api instance >/dev/null 2>&1
}

# Claude Code cloud sandboxes block outbound port 22 even on full network
# access. There, everything goes over HTTPS instead.
TRANSPORT=""
transport() {
  if [[ -z "$TRANSPORT" ]]; then
    TRANSPORT="${NS_MAC_TRANSPORT:-}"
    if [[ -z "$TRANSPORT" ]]; then
      if command -v ssh >/dev/null 2>&1 \
        && timeout 5 bash -c 'exec 3<>/dev/tcp/ssh.iad4.namespace.so/22' 2>/dev/null; then
        TRANSPORT=ssh
      else
        TRANSPORT=https
      fi
    fi
  fi
  printf '%s' "$TRANSPORT"
}

https_ready() {
  is_running && api exec --timeout 60 -- /usr/bin/true >/dev/null 2>&1
}

wait_for_https() {
  local tries=0
  while (( tries < 60 )); do
    if api exec --timeout 30 -- /usr/bin/true >/dev/null 2>&1; then
      return 0
    fi
    tries=$((tries + 1))
    if (( tries % 6 == 0 )); then
      echo "waiting for the command agent on $DEVBOX_NAME (${tries}/60)"
    fi
    sleep 5
  done
  echo "error: $DEVBOX_NAME did not accept HTTPS commands" >&2
  exit 1
}

remote_ready() {
  if [[ "$(transport)" == https ]]; then
    https_ready
  else
    ssh_ready
  fi
}

ssh_ready() {
  [[ -f "$SSH_CONFIG" ]] || return 1
  ssh -F "$SSH_CONFIG" -o ConnectTimeout=8 "$SSH_HOST" -- /usr/bin/uname -m >/dev/null 2>&1
}

ssh_cmd() {
  if [[ ! -f "$SSH_CONFIG" ]]; then
    echo "error: missing $SSH_CONFIG. Run start first." >&2
    exit 1
  fi
  local rc=0
  ssh -F "$SSH_CONFIG" "$SSH_HOST" "$@" || rc=$?
  if [[ $rc -eq 0 || $rc -ne 255 ]]; then
    return "$rc"
  fi
  echo "warn: SSH dropped; refreshing the instance key and retrying" >&2
  close_ssh_master
  if is_running; then
    api write-ssh >/dev/null || true
  fi
  ssh -F "$SSH_CONFIG" "$SSH_HOST" "$@"
}

wait_for_ssh() {
  local tries=0
  while (( tries < 60 )); do
    if ssh -F "$SSH_CONFIG" -o ConnectTimeout=10 "$SSH_HOST" -- /usr/bin/uname -m >/dev/null 2>&1; then
      return 0
    fi
    tries=$((tries + 1))
    if (( tries % 6 == 0 )); then
      echo "waiting for SSH on $DEVBOX_NAME (${tries}/60)"
    fi
    sleep 5
  done
  echo "error: SSH to $DEVBOX_NAME did not accept the instance key" >&2
  exit 1
}

close_ssh_master() {
  if [[ -S "$SSH_DIR/${SSH_HOST}.ctl" || -S "$SSH_DIR/${SSH_HOST}.ctl=D" ]]; then
    ssh -F "$SSH_CONFIG" -O exit "$SSH_HOST" >/dev/null 2>&1 || true
  fi
  rm -f "$SSH_DIR/${SSH_HOST}.ctl" "$SSH_DIR/${SSH_HOST}.ctl="* 2>/dev/null || true
}

ensure() {
  auth_check
  api ensure
}

print_running_instances() {
  # `nsc list --all` wants a TTY. Plain `nsc list -o json` is enough.
  local raw
  raw="$(nsc list -o json 2>/dev/null || true)"
  if [[ -z "$raw" || "$raw" == "null" ]]; then
    echo "none"
    return 0
  fi
  printf '%s\n' "$raw"
}

status() {
  auth_check
  echo "Devbox: $DEVBOX_NAME"
  echo
  api status
  echo
  echo "Running instances:"
  print_running_instances
  echo
  if is_running; then
    echo "compute: running. Run make ns-mac-done when your last command is finished."
  else
    echo "compute: stopped"
  fi
  echo "cost: macOS M is \$0.06/min while running. Stopped compute is free. Prefer make ns-mac-qa."
  echo "exec: $(transport) (native SSH via GetSSHConfig, or HTTPS CommandService). Do not use the devbox CLI, nsc ssh, or nsc proxy."
}

start() {
  auth_check
  if [[ "$(transport)" == https ]]; then
    if https_ready; then
      echo "ok: $DEVBOX_NAME already reachable over HTTPS. Run make ns-mac-done when you are finished."
      return 0
    fi
    ensure
    api activate
    wait_for_https
    echo "ok: $DEVBOX_NAME is up over HTTPS exec. Run make ns-mac-done when you are finished."
    return 0
  fi
  if ssh_ready; then
    echo "ok: $DEVBOX_NAME already reachable over SSH. Run make ns-mac-done when you are finished."
    return 0
  fi
  ensure
  api activate
  close_ssh_master
  api write-ssh >/dev/null
  wait_for_ssh
  echo "ok: $DEVBOX_NAME is up over native SSH. Run make ns-mac-done when you are finished."
}

stop() {
  auth_check
  close_ssh_master
  api stop
}

finish() {
  auth_check
  close_ssh_master
  api done --client "$CLIENT"
}

maybe_stop() {
  local was="${1:-0}"
  if keep_requested; then
    echo "ok: leaving $DEVBOX_NAME running (KEEP=${NS_MAC_KEEP:-${KEEP:-1}}). Run make ns-mac-done after your last command."
    return 0
  fi
  if [[ "$was" == "1" ]]; then
    return 0
  fi
  echo "ok: stopping $DEVBOX_NAME (KEEP=0 and this command started it)"
  stop
}

# OpenSSH runs the guest login shell with -c and joins argv with spaces.
# `ssh host bash -lc "cd x && y"` becomes `zsh -c "bash -lc cd x && y"`.
# Send one script on stdin instead.
exec_remote() {
  if [[ $# -eq 0 ]]; then
    echo "error: pass a command after --" >&2
    exit 64
  fi
  if ! remote_ready; then
    start
  fi
  local script
  if [[ $# -ge 3 && "$1" == /bin/bash && "$2" == -lc ]]; then
    script="$3"
  else
    script="$*"
  fi
  local body
  body="set -euo pipefail
export PATH=\"/opt/homebrew/bin:/usr/local/bin:\$PATH\"
mkdir -p $LEASE_DIR && touch $LEASE_DIR/$CLIENT
if [ -d '$REMOTE_VOLUME' ]; then
  export PILLIE_DERIVED_DATA=\"\${PILLIE_DERIVED_DATA:-$REMOTE_VOLUME/cache/PillieDerivedData-pillie}\"
fi
cd '$REMOTE_DIR'
${script}"
  if [[ "$(transport)" == https ]]; then
    api exec --stream --poll "${NS_MAC_POLL:-5}" --timeout "${NS_MAC_EXEC_TIMEOUT:-5400}" \
      -- /bin/bash --login -c "$body"
    return
  fi
  ssh -F "$SSH_CONFIG" "$SSH_HOST" -- bash --login -s <<<"$body"
}

ensure_tools_remote() {
  check_sync "${REF:-}"
  start
  sync_ref "${REF:-}"
  exec_remote "Pillie/scripts/ensure-qa-tools.sh"
}

check_sync() {
  local ref="${1:-}"
  local using_head=0
  if [[ -z "$ref" ]]; then
    ref="$(git -C "$REPO_ROOT" rev-parse HEAD)"
    using_head=1
  fi
  if [[ "$using_head" == "1" && "${NS_MAC_ALLOW_DIRTY:-0}" != "1" ]]; then
    if ! git -C "$REPO_ROOT" diff --quiet || ! git -C "$REPO_ROOT" diff --cached --quiet; then
      echo "error: uncommitted changes. Commit and push before verifying on the Mac." >&2
      git -C "$REPO_ROOT" status --short >&2
      echo "hint: the Mac syncs HEAD, not your working tree. NS_MAC_ALLOW_DIRTY=1 skips this check." >&2
      exit 1
    fi
  fi
  git -C "$REPO_ROOT" fetch origin --quiet >/dev/null 2>&1 || true
  if [[ "${NS_MAC_ALLOW_UNPUSHED:-0}" != "1" ]]; then
    if ! git -C "$REPO_ROOT" branch -r --contains "$ref" | grep -q .; then
      echo "error: $ref is not on a remote. Push this branch, then retry." >&2
      echo "  git push -u origin HEAD" >&2
      exit 1
    fi
  fi
  echo "ok: $ref is on a remote"
}

sync_ref() {
  local ref="${1:-}"
  if [[ -z "$ref" ]]; then
    ref="$(git -C "$REPO_ROOT" rev-parse HEAD)"
  fi
  check_sync "$ref"
  echo "syncing $REMOTE_DIR to $ref"
  exec_remote "git fetch --prune origin
if ! git cat-file -e ${ref}^{commit} 2>/dev/null; then
  git fetch origin '$ref'
fi
if ! git cat-file -e ${ref}^{commit}; then
  echo 'error: $ref missing after fetch. Push from the Cloud Agent first.' >&2
  exit 1
fi
git reset --hard '$ref'
echo ok: \$(git rev-parse --short HEAD)"
}

diagnose_remote() {
  exec_remote /bin/bash -lc 'set -euo pipefail
echo "Host: $(hostname)"
echo "User: $(whoami)"
echo "Pwd:  $(pwd)"
echo "Kernel: $(uname -srm)"
sw_vers
echo
xcodebuild -version
echo
xcode-select -p
echo
echo "Xcode apps:"
ls /Applications | grep -i xcode || true
echo
cd /Users/runner/workspaces/pillie
git rev-parse --abbrev-ref HEAD || true
git rev-parse --short HEAD
ls Pillie >/dev/null
echo
if [[ -S /var/run/devbox/socks/control ]]; then
  echo "ok: devbox agent socket /var/run/devbox/socks/control"
else
  echo "warn: missing /var/run/devbox/socks/control"
fi
if lsof -nP -iTCP:22210 -sTCP:LISTEN >/dev/null 2>&1; then
  echo "ok: devbox agent listening on 22210"
fi
echo "tools: axe=$(command -v axe || echo missing) magick=$(command -v magick || echo missing)"
if [[ -x /Users/runner/workspaces/pillie/Pillie/scripts/ensure-qa-tools.sh ]]; then
  /Users/runner/workspaces/pillie/Pillie/scripts/ensure-qa-tools.sh --check || true
fi
echo "ok: repo /Users/runner/workspaces/pillie"'
}

pull_qa_artifacts() {
  mkdir -p "$ARTIFACT_DIR"
  if [[ "$(transport)" == https ]]; then
    api download --optional /tmp/sim_screenshot.png "$ARTIFACT_DIR/pillie_simulator.png"
    api download /tmp/sim_screenshot_1x.png "$ARTIFACT_DIR/pillie_simulator_1x.png"
    api download --optional /tmp/pillie_ax.txt "$ARTIFACT_DIR/pillie_ax.txt"
    api download --optional /tmp/pillie_qa.json "$ARTIFACT_DIR/pillie_qa.json"
    return 0
  fi
  scp -F "$SSH_CONFIG" "$SSH_HOST:/tmp/sim_screenshot.png" "$ARTIFACT_DIR/pillie_simulator.png" || true
  scp -F "$SSH_CONFIG" "$SSH_HOST:/tmp/sim_screenshot_1x.png" "$ARTIFACT_DIR/pillie_simulator_1x.png"
  scp -F "$SSH_CONFIG" "$SSH_HOST:/tmp/pillie_ax.txt" "$ARTIFACT_DIR/pillie_ax.txt" || true
  scp -F "$SSH_CONFIG" "$SSH_HOST:/tmp/pillie_qa.json" "$ARTIFACT_DIR/pillie_qa.json" || true
  if [[ ! -f "$ARTIFACT_DIR/pillie_simulator_1x.png" ]]; then
    echo "error: missing $ARTIFACT_DIR/pillie_simulator_1x.png" >&2
    exit 1
  fi
  echo "ok: $ARTIFACT_DIR/pillie_simulator_1x.png"
  if [[ -f "$ARTIFACT_DIR/pillie_qa.json" ]]; then
    echo "ok: $ARTIFACT_DIR/pillie_qa.json"
  fi
}

remote_qa_args() {
  local args=()
  if [[ "${CAPTURE_ONLY:-0}" == "1" ]]; then
    args+=(--capture-only)
  elif [[ "${SKIP_BUILD:-0}" == "1" ]]; then
    args+=(--skip-build)
  fi
  if [[ "${FORCE_BUILD:-0}" == "1" ]]; then
    args+=(--force-build)
  fi
  printf '%s' "${args[*]}"
}

qa_remote() {
  mkdir -p "$ARTIFACT_DIR"
  check_sync "${REF:-}"
  start
  sync_ref "${REF:-}"
  exec_remote "Pillie/scripts/ensure-qa-tools.sh"
  exec_remote "Pillie/scripts/sim-qa.sh $(remote_qa_args)"
  pull_qa_artifacts
}

# Ship flow files, run them in one remote job, pull one archive back.
# The Mac checkout follows HEAD for scripts only; the app stays as last built.
flow_remote() {
  if [[ $# -eq 0 ]]; then
    echo "error: pass one or more .flow files" >&2
    exit 64
  fi
  local sha stage=/tmp/pillie-flow ship="" names=() f name
  sha="$(git -C "$REPO_ROOT" rev-parse HEAD)"
  for f in "$@"; do
    [[ -f "$f" ]] || { echo "error: missing flow $f" >&2; exit 2; }
    name="$(basename "$f" .flow)"
    names+=("$name")
    ship+="printf '%s' '$(base64 -w0 <"$f")' | base64 --decode >$stage/$name.flow
"
  done
  local unsynced="exit 3"
  [[ "${NS_MAC_ALLOW_UNSYNCED:-0}" == "1" ]] && unsynced="echo 'warn: running the Mac'\''s older runner'"
  local rc=0
  NS_MAC_POLL="${NS_MAC_POLL:-0.5}" exec_remote "rm -rf $stage $stage.tgz && mkdir -p $stage
if [ \"\$(git rev-parse HEAD)\" != '$sha' ]; then
  if ! { git fetch --quiet origin && git reset --quiet --hard '$sha'; }; then
    echo 'error: the Mac cannot check out ${sha:0:12}; push first (the runner and its helpers come from HEAD)' >&2
    $unsynced
  fi
fi
${ship}rc=0
for n in ${names[*]}; do Pillie/scripts/sim-flow.sh $stage/\$n.flow $stage/\$n || rc=1; done
tar -C $stage -czf $stage.tgz --exclude '*.flow' .
exit \$rc" || rc=$?
  (( rc == 3 )) && return 3
  mkdir -p "$ARTIFACT_DIR/flows"
  for name in "${names[@]}"; do rm -rf "${ARTIFACT_DIR:?}/flows/$name"; done
  local pulled=0
  if [[ "$(transport)" == https ]]; then
    api download "$stage.tgz" "$ARTIFACT_DIR/flows/.last.tgz" >/dev/null && pulled=1
  else
    scp -q -F "$SSH_CONFIG" "$SSH_HOST:$stage.tgz" "$ARTIFACT_DIR/flows/.last.tgz" && pulled=1
  fi
  if (( pulled == 0 )) || ! tar -C "$ARTIFACT_DIR/flows" -xzf "$ARTIFACT_DIR/flows/.last.tgz"; then
    echo "error: no results came back from the Mac" >&2
    return 1
  fi
  rm -f "$ARTIFACT_DIR/flows/.last.tgz"
  # The verdict is each report's own ok field, not whether a file arrived.
  for name in "${names[@]}"; do
    if python3 -c 'import json, sys; sys.exit(0 if json.load(open(sys.argv[1]))["ok"] else 1)' \
      "$ARTIFACT_DIR/flows/$name/report.json" 2>/dev/null; then
      echo "ok:   $ARTIFACT_DIR/flows/$name/report.json"
    else
      echo "FAIL: $ARTIFACT_DIR/flows/$name/report.json"
      rc=1
    fi
  done
  return "$rc"
}

screenshot_remote() {
  qa_remote
}

run_oneshot() {
  local was=0
  if is_running; then
    was=1
  fi
  local rc=0
  "$@" || rc=$?
  maybe_stop "$was" || true
  return "$rc"
}

verify_remote() {
  if [[ $# -eq 0 ]]; then
    run_oneshot qa_remote
    return
  fi
  local ref="${REF:-}"
  local rc=0
  check_sync "$ref" || rc=$?
  if [[ $rc -eq 0 ]]; then
    start || rc=$?
  fi
  if [[ $rc -eq 0 ]]; then
    sync_ref "$ref" || rc=$?
  fi
  if [[ $rc -eq 0 ]]; then
    exec_remote "Pillie/scripts/ensure-qa-tools.sh" || rc=$?
  fi
  if [[ $rc -eq 0 ]]; then
    exec_remote "$@" || rc=$?
  fi
  if keep_requested; then
    echo "ok: leaving $DEVBOX_NAME running (KEEP=${NS_MAC_KEEP:-${KEEP:-1}}). Run make ns-mac-done after your last command."
  else
    echo "ok: stopping $DEVBOX_NAME after verify (KEEP=0)"
    stop || true
  fi
  return "$rc"
}

cmd="${1:-}"
if [[ $# -gt 0 ]]; then
  shift
fi
# Resolve once here, not in a $(…) subshell, so the port 22 probe runs once.
transport >/dev/null

case "$cmd" in
  ""|-h|--help) usage ;;
  install-cli) install_cli ;;
  hydrate-auth) hydrate_auth ;;
  auth-check) auth_check && echo "ok: Namespace auth" ;;
  status) status ;;
  ensure) ensure ;;
  start) start ;;
  stop) stop ;;
  "done") finish ;;
  exec)
    if [[ "${1:-}" == "--" ]]; then
      shift
    fi
    run_oneshot exec_remote "$@"
    ;;
  check-sync) check_sync "${1:-}" ;;
  sync) run_oneshot sync_ref "${1:-}" ;;
  diagnose) run_oneshot diagnose_remote ;;
  ensure-tools) run_oneshot ensure_tools_remote ;;
  qa) run_oneshot qa_remote ;;
  screenshot) run_oneshot screenshot_remote ;;
  flow) run_oneshot flow_remote "$@" ;;
  verify)
    if [[ "${1:-}" == "--" ]]; then
      shift
    fi
    verify_remote "$@"
    ;;
  *)
    echo "Unknown argument: $cmd" >&2
    usage >&2
    exit 2
    ;;
esac
