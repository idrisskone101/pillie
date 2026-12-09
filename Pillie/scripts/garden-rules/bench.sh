#!/usr/bin/env bash
# Times the garden's settle over 1, 3 and 10 years of log in a release build, on Linux.
# Usage: scripts/garden-rules/bench.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
swift="${SWIFT:-/opt/swift/usr/bin/swift}"
"$swift" run -c release --package-path "$here" GardenBench
