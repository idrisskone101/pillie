#!/usr/bin/env python3
"""Renders the frames used on the Paper board "A2 · Motion specs (ENG-251)" into frames/.

Run from this folder after build.py: python3 frames.py
Each frame is the preview at one time, so the board and the preview cannot disagree.
"""
import pathlib, subprocess
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw

here = pathlib.Path(__file__).parent
out = here / "frames"

# name: (scene, [times in ms], reduce motion, crop in points or None for the whole phone)
CARD = (0, 234, 390, 712)
CAPSULE = (62, 741, 328, 831)
ONLY = None  # set to a list of set names to render only those
SETS = {
    "open": ("open", [0, 80, 160, 260, 700], 0, None),
    "cancel": ("cancel", [0, 100, 200, 300, 560], 0, None),
    "done": ("done", [0, 160, 280, 400, 860], 0, None),
    "open-rm": ("open", [0, 110, 220], 1, None),
    "tab": ("tab02", [0, 120, 640], 0, None),
    "pill1": ("tab01", [0, 100, 200, 320, 640], 0, CAPSULE),
    "pill2": ("tab02", [0, 100, 200, 320, 640], 0, CAPSULE),
    "fold": ("fold", [0, 80, 160, 520], 0, None),
    "late": ("late", [0, 200, 500], 0, CARD),
    "wash": ("done", [260, 330, 420, 860], 0, CARD),
    "undo": ("undo", [0, 100, 420], 0, CARD),
}

def shot(job):
    name, scene, t, rm, crop = job
    f = out / f"{name}-{t}.png"
    subprocess.run([str(here / "capture.sh"), scene, str(t), str(f), str(rm), "0"], check=True)
    im = Image.open(f).convert("RGBA")
    if crop:
        im = im.crop(tuple(2 * v for v in crop))
        radius = 0
    else:
        radius = 96
    if radius:
        mask = Image.new("L", im.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, im.size[0] - 1, im.size[1] - 1), radius, fill=255)
        im.putalpha(mask)
    im.save(f)
    return f.name

import sys
ONLY = sys.argv[1:] or None
jobs = [(n, s, t, rm, c) for n, (s, ts, rm, c) in SETS.items() if not ONLY or n in ONLY for t in ts]
with ThreadPoolExecutor(2) as ex:
    print(len(list(ex.map(shot, jobs))), "frames")
