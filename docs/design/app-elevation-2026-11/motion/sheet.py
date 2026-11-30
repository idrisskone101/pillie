#!/usr/bin/env python3
"""Contact sheet of one scene. Usage: sheet.py <out.png> <scene> <t1,t2,...> [rm]"""
import subprocess, sys, tempfile, pathlib
from PIL import Image
out, scene, times = sys.argv[1], sys.argv[2], sys.argv[3].split(",")
rm = sys.argv[4] if len(sys.argv) > 4 else "0"
here = pathlib.Path(__file__).parent
tmp = pathlib.Path(tempfile.mkdtemp())
sheet = Image.new("RGB", (400 * len(times) - 10, 844), "#888")
for i, t in enumerate(times):
    f = tmp / f"{t}.png"
    subprocess.run([str(here / "capture.sh"), scene, t, str(f), rm], check=True)
    sheet.paste(Image.open(f).resize((390, 844)), (400 * i, 0))
sheet.save(out)
