#!/usr/bin/env bash
# Parity for a few plants on their own, in a private copy, so plants written side by side do not break each other.
# Usage: scripts/garden-rig/check-plants.sh kind:File.swift [kind:File.swift ...]   (File.swift is in Plant/Recipes/)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
app="$here/../../Pillie"
work="$(mktemp -d "${TMPDIR:-/tmp}/garden-plants.XXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/Pillie/Views/Garden/Plant/Recipes" "$work/Pillie/Resources" "$work/scripts"
cp -r "$here" "$work/scripts/garden-rig"
cp "$app/Views/Garden/PlantKind.swift" "$work/Pillie/Views/Garden/"
cp "$app"/Views/Garden/Plant/*.swift "$work/Pillie/Views/Garden/Plant/"
ln -s "$(cd "$app/Resources" && pwd)/GardenParts.bin" "$work/Pillie/Resources/GardenParts.bin"
recipes="$work/Pillie/Views/Garden/Plant/Recipes"
(cd "$app/Views/Garden/Plant/Recipes" && git ls-files . | xargs -I{} cp {} "$recipes/")
kinds=() table=""
for pair in "$@"; do
  kind="${pair%%:*}"
  cp "$app/Views/Garden/Plant/Recipes/${pair#*:}" "$recipes/"
  kinds+=("\"$kind\"")
  table+=".$kind: $kind, "
done
printf 'import Foundation\nextension PlantRecipe { static let thirdBatch: [PlantKind: Build] = [:] }\n' > "$recipes/ThirdBatch.swift"
printf 'import Foundation\nextension PlantRecipe { static let checked: [PlantKind: Build] = [%s] }\n' "$table" > "$recipes/Checked.swift"
sed -i 's/\[firstBatch, secondBatch, thirdBatch\]/[firstBatch, secondBatch, thirdBatch, checked]/' "$work/Pillie/Views/Garden/Plant/PlantRecipes.swift"
species="$(IFS=,; echo "${kinds[*]}")"
python3 - "$work/scripts/garden-rig/cases.json" "$species" <<'PY'
import json, sys
path, species = sys.argv[1], json.loads("[" + sys.argv[2] + "]")
spec = json.load(open(path))
spec["species"] = species
json.dump(spec, open(path, "w"))
PY
TMPDIR="$work" "$work/scripts/garden-rig/run.sh"
