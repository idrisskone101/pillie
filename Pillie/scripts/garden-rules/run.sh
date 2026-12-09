#!/usr/bin/env bash
# Runs the garden's rule tests on Linux: GardenTypes.swift, Garden.swift and PlantKind.swift with
# PillieTests/GardenTests.swift, linked in from the app. Needs only a Swift toolchain.
# Usage: scripts/garden-rules/run.sh [swift test arguments]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
swift="${SWIFT:-/opt/swift/usr/bin/swift}"
"$swift" test --package-path "$here" "$@"
