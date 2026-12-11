#!/usr/bin/env bash
# Runs the garden's rule tests on Linux: GardenTypes.swift, Garden.swift, PlantKind.swift,
# GardenDebugSamples.swift, GardenHint.swift, GardenCanPitch.swift, GardenLayout.swift, GardenRain.swift,
# GardenCloseUp.swift, GardenFingerSpeed.swift, GardenShears.swift, GardenPillRow.swift, GardenPotAction.swift, SeedMenu/SeedMenuTypes.swift, StreakWalk.swift and
# GardenDayWalk.swift, and Services/GardenReport.swift, with PillieTests/GardenTests.swift, GardenWallTests.swift, GardenWateringTests.swift,
# GardenCloseUpTests.swift, GardenShearsTests.swift, GardenMissedTests.swift, GardenSeedMenuTests.swift,
# GardenCanTests.swift, GardenFirstDaysTests.swift, GardenPillRowTests.swift, GardenPotActionTests.swift and GardenReportTests.swift, linked in from the app. Needs only a Swift toolchain. StreakVerdict's init
# from a PillScheduleSnapshot lives in StreakVerdict+Snapshot.swift, which needs the app, so it stays out.
# Usage: scripts/garden-rules/run.sh [swift test arguments]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
swift="${SWIFT:-/opt/swift/usr/bin/swift}"
"$swift" test --package-path "$here" "$@"
