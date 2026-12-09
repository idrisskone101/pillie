#!/usr/bin/env bash
# Pours the can by hand over seeds, daisies and tomatoes on every shelf, on the wall and up close,
# and checks that the plant under the finger drinks, no other pot does, and every drop is felt once.
# Builds the app's own water, can and plant rig. Needs swiftc (the Linux toolchain is fine).
# Usage: scripts/garden-pour/run.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
app="$here/../../Pillie"
garden="$app/Views/Garden"
swiftc="${SWIFTC:-$(command -v swiftc || echo /opt/swift/usr/bin/swiftc)}"
out="${TMPDIR:-/tmp}/garden-pour"
mkdir -p "$out"

sources=("$garden/PlantKind.swift" "$garden/GardenLayout.swift" "$garden/GardenPour.swift" "$garden/Garden.swift"
  "$garden/GardenTypes.swift" "$garden/GardenDayWalk.swift" "$app/Models/StreakWalk.swift")
for f in "$garden"/Plant/*.swift "$garden"/Plant/Recipes/*.swift; do
  grep -q '^import SwiftUI' "$f" || sources+=("$f")
done
"$swiftc" -O -swift-version 5 -module-name GardenPour -o "$out/pour" "${sources[@]}" "$here/main.swift"
"$out/pour" "$app/Resources/GardenParts.bin"
