#!/usr/bin/env python3
"""Stack the per-line renders into one transparent PNG per specimen cell and weight-ladder row."""
import json, os
from PIL import Image
from copy_table import LANGS20
from gen import LADDER, WEIGHTS
HERE = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(HERE, "r"); S = 3
PADX, PADY = 4, 6
res = json.load(open(os.path.join(R, "all.json")))
os.makedirs(os.path.join(R, "sheets"), exist_ok=True)
sizes = {}
def paste(canvas, id, x, y):
    im = Image.open(os.path.join(R, id + ".png")).convert("RGBA")
    canvas.alpha_composite(im, (int((x - PADX) * S), int((y - PADY) * S)))
for l in LANGS20:
    for mode in ("today", "rounded"):
        ids = [f"spec/{l}_{mode}_{i}" for i in range(4)]
        gaps = [4, 2, 8, 0]
        W = 330; H = sum(res[i]["h"] for i in ids) + sum(gaps) + 16
        c = Image.new("RGBA", (W * S, int(H * S)), (0, 0, 0, 0)); y = 8
        for i, g in zip(ids, gaps):
            w = res[i]["w"]
            x = W - 10 - w if l in ("ar", "ur") else 10
            paste(c, i, x, y); y += res[i]["h"] + g
        name = f"sheets/spec_{l}_{mode}"; c.save(os.path.join(R, name + ".png")); sizes[name] = [W, H]
COL = 150
for l in LADDER:
    for mode in ("today", "rounded"):
        W = COL * len(WEIGHTS); H = 44
        c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
        for k, w in enumerate(WEIGHTS):
            paste(c, f"lad/{l}_{mode}_{w}", k * COL + 4, 6)
        name = f"sheets/lad_{l}_{mode}"; c.save(os.path.join(R, name + ".png")); sizes[name] = [W, H]
json.dump(sizes, open(os.path.join(R, "sheets", "sizes.json"), "w"))
# contact sheet for review
rows = ["ru","el","ar","ur","th","hi","bn","ta","ml","ja","ko","zh-Hans"]
sheet = Image.new("RGBA", (660 * S, sum(int(sizes[f"sheets/spec_{l}_today"][1] * S) for l in rows)), (239, 237, 233, 255)); y = 0
for l in rows:
    for k, mode in enumerate(("today", "rounded")):
        sheet.alpha_composite(Image.open(os.path.join(R, f"sheets/spec_{l}_{mode}.png")), (k * 330 * S, y))
    y += int(sizes[f"sheets/spec_{l}_today"][1] * S)
sheet.convert("RGB").resize((sheet.width // 2, sheet.height // 2), Image.LANCZOS).save(os.path.join(R, "sheets", "spec_review.png"))
lad = Image.new("RGBA", (750 * S, 44 * S * 2 * len(LADDER)), (239, 237, 233, 255)); y = 0
for l in LADDER:
    for mode in ("today", "rounded"):
        lad.alpha_composite(Image.open(os.path.join(R, f"sheets/lad_{l}_{mode}.png")), (0, y)); y += 44 * S
lad.convert("RGB").resize((lad.width // 2, lad.height // 2), Image.LANCZOS).save(os.path.join(R, "sheets", "lad_review.png"))
print("ok", len(sizes))
