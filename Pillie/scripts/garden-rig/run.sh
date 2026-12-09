#!/usr/bin/env bash
# Proves the Swift plant rig matches engine.js: builds the pure-Swift rig with swift-dump,
# runs both, and compares. Needs swiftc (Linux toolchain is fine) and Node 22.
# engine.js is the prototype's engine, copied from swift-port-kit/engine/engine.js, with the touch damping changed on
# purpose (see the comment above addChain in engine.js); the kit's copy still has the old numbers.
# Usage: scripts/garden-rig/run.sh [path/to/engine.js]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
app="$here/../../Pillie"
plant="$app/Views/Garden/Plant"
parts="$app/Resources/GardenParts.bin"
engine="${1:-$here/engine.js}"
node="${NODE:-$(command -v node || echo /opt/node22/bin/node)}"
swiftc="${SWIFTC:-$(command -v swiftc || echo /opt/swift/usr/bin/swiftc)}"
out="${TMPDIR:-/tmp}/garden-rig"
mkdir -p "$out"

sources=("$app/Views/Garden/PlantKind.swift")
for f in "$plant"/*.swift "$plant"/Recipes/*.swift; do
  grep -q '^import SwiftUI' "$f" || sources+=("$f")
done
"$swiftc" -O -swift-version 5 -module-name GardenRig -o "$out/swift-dump" "${sources[@]}" "$here/swift-dump/main.swift"

"$out/swift-dump" "$here/cases.json" "$parts" > "$out/swift.json"
"$node" "$here/js-reference.mjs" "$engine" "$parts" > "$out/js32.json"
FLOAT64=1 "$node" "$here/js-reference.mjs" "$engine" "$parts" > "$out/js64.json"
"$node" "$here/compare.mjs" "$out/js32.json" "$out/js64.json" "$out/swift.json"
