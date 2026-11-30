#!/bin/bash
# Captures one phone frame of the preview. Usage: capture.sh <scene> <t ms> <out.png> [rm]
# Chrome headless has a minimum window width, so the window is wider than the phone and crop.py trims it.
DIR="$(cd "$(dirname "$0")" && pwd)"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu --hide-scrollbars \
  --force-device-scale-factor=2 --window-size=600,844 --virtual-time-budget=2500 --run-all-compositor-stages-before-draw \
  --screenshot="$3" "file://$DIR/motion-preview.html?bare=1&round=${5:-1}&scene=$1&t=$2&rm=${4:-0}" >/dev/null 2>&1
python3 - "$3" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).crop((0, 0, 780, 1688)); im.save(sys.argv[1])
PY
