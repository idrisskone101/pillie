#!/usr/bin/env bash
# Scripted fingers against the Swift plant rig: how closely a touched part follows the finger and how
# much it bounces after. Needs swiftc (Linux toolchain is fine). Usage: scripts/garden-rig/touch.sh [slop]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
app="$here/../../Pillie"
plant="$app/Views/Garden/Plant"
swiftc="${SWIFTC:-$(command -v swiftc || echo /opt/swift/usr/bin/swiftc)}"
out="${TMPDIR:-/tmp}/garden-rig"
mkdir -p "$out"
sources=("$app/Views/Garden/PlantKind.swift")
for f in "$plant"/*.swift "$plant"/Recipes/*.swift; do
  grep -q '^import SwiftUI' "$f" || sources+=("$f")
done
"$swiftc" -O -swift-version 5 -module-name GardenRig -o "$out/touch" "${sources[@]}" "$here/touch/main.swift" 2>&1 | grep -v warning: | grep -E "error" -A3 || true
"$out/touch" "$app/Resources/GardenParts.bin" "${1:-0}"
