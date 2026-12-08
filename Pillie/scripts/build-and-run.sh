#!/usr/bin/env bash
# build-and-run.sh — Build, install, and launch Pillie on the simulator.
# Usage:
#   ./scripts/build-and-run.sh              # build + install + headless launch
#   ./scripts/build-and-run.sh --build-only # build only
#   ./scripts/build-and-run.sh --run-only   # install + headless launch (skip build)
#   ./scripts/build-and-run.sh --console    # build + install + blocking console launch
#   PILLIE_DERIVED_DATA=/tmp/PillieDerivedData-demo ./scripts/build-and-run.sh

set -euo pipefail

SCHEME="${PILLIE_SCHEME:-Pillie}"
PROJECT="Pillie.xcodeproj"
case "$SCHEME" in
  PillieClip) BUNDLE_ID="com.idrisskone.pillie.Clip" ;;
  *) BUNDLE_ID="com.idrisskone.pillie" ;;
esac
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$SCRIPT_DIR/.."
REPO_ROOT="$(cd "$PROJECT_DIR/.." && pwd)"
. "$SCRIPT_DIR/xcode-env.sh"
pillie_select_developer_dir
UDID="$(pillie_default_simulator_udid)"
DERIVED_DATA="$(pillie_derived_data_for_repo_root "$REPO_ROOT")"

APP_PATH="$DERIVED_DATA/Build/Products/Debug-iphonesimulator/$SCHEME.app"
BUILD=1
RUN=1
CONSOLE=0

usage() {
  cat <<EOF
Usage: $0 [--build-only] [--run-only] [--console]

Options:
  --build-only  Build the app and skip install/launch.
  --run-only    Install and launch the existing build.
  --console     Launch attached to the blocking app console.

Default launch is headless so the command returns after simctl prints the app PID.

Environment:
  PILLIE_DERIVED_DATA=/tmp/PillieDerivedData-demo
  PILLIE_SCHEME=PillieClip       build or run the App Clip instead of the app
  PILLIE_SIMULATOR_UDID=<simulator-udid>
  PILLIE_BUILD_JOBS=<n>          compile cores (default 4)
  PILLIE_KEEP_EXTRA_SIMS=YES     leave other booted simulators running
EOF
}

for arg in "$@"; do
  case "$arg" in
    --build-only)
      BUILD=1
      RUN=0
      ;;
    --run-only)
      BUILD=0
      RUN=1
      ;;
    --console)
      CONSOLE=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      usage >&2
      exit 2
      ;;
  esac
done

build() {
  local jobs
  jobs="$(pillie_build_jobs)"
  echo "▸ Building $SCHEME..."
  echo "▸ DerivedData: $DERIVED_DATA"
  echo "▸ Jobs: $jobs (PILLIE_BUILD_JOBS to override)"
  if [[ -n "${DEVELOPER_DIR:-}" ]]; then
    echo "▸ DeveloperDir: $DEVELOPER_DIR"
  fi
  cd "$PROJECT_DIR"
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -sdk iphonesimulator \
    -destination "id=$UDID" \
    -derivedDataPath "$DERIVED_DATA" \
    -configuration Debug \
    -jobs "$jobs" \
    build 2>&1 | pillie_filter_xcodebuild
}

install_app() {
  echo "▸ Installing on $UDID..."
  xcrun simctl install "$UDID" "$APP_PATH"
}

launch_app() {
  if [[ "$CONSOLE" == "1" ]]; then
    echo "▸ Launching $BUNDLE_ID with blocking console..."
    xcrun simctl launch --terminate-running-process --console "$UDID" "$BUNDLE_ID"
  else
    echo "▸ Launching $BUNDLE_ID headlessly..."
    xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE_ID"
  fi
}

pillie_shutdown_extra_simulators "$UDID"

BOOT_PID=""
if [[ "$RUN" == "1" ]]; then
  echo "▸ Booting simulator $UDID..."
  pillie_boot_simulator "$UDID" &
  BOOT_PID=$!
fi

if [[ "$BUILD" == "1" ]]; then
  build
fi

if [[ "$RUN" == "1" ]]; then
  if [[ -n "$BOOT_PID" ]] && ! wait "$BOOT_PID"; then
    echo "▸ Simulator boot retry"
    pillie_boot_simulator "$UDID"
  fi
  install_app
  launch_app
fi
