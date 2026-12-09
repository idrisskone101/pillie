#!/usr/bin/env bash
# Runs the garden's rule tests on Linux: GardenTypes.swift, Garden.swift, PlantKind.swift,
# GardenDebugSamples.swift, GardenHint.swift, GardenLayout.swift, GardenRain.swift, GardenCloseUp.swift
# and GardenShears.swift with PillieTests/GardenTests.swift, GardenWallTests.swift,
# GardenWateringTests.swift, GardenCloseUpTests.swift, GardenShearsTests.swift and GardenMissedTests.swift, linked in from the app. Needs only a
# Swift toolchain. StreakWalk.swift and GardenDayWalk.swift stay out: StreakVerdict is built from
# PillScheduleSnapshot, which needs the app.
# Usage: scripts/garden-rules/run.sh [swift test arguments]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
swift="${SWIFT:-/opt/swift/usr/bin/swift}"
"$swift" test --package-path "$here" "$@"
