#!/usr/bin/env python3
"""Compose the evidence plates for the Paper board: the 20-language table and the weight ladder.
Labels are Allo, drawn by the same iOS probe. Usage: python3 plates.py <probe-sim> <AlloVariable.ttf> [udid]"""
import json, os, sys
from PIL import Image
import gen
from copy_table import LANGS20, NAMES
from board_html import FONTS
HERE = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(HERE, "r"); S = 3
gen.PROBE, gen.ALLO = sys.argv[1], sys.argv[2]; gen.UDID = sys.argv[3] if len(sys.argv) > 3 else "booted"
res = json.load(open(os.path.join(R, "all.json"))); sizes = json.load(open(os.path.join(R, "sheets/sizes.json")))
LAD_NAMES = {"ru":"Russian","el":"Greek","ar":"Arabic","hi":"Hindi","ta":"Tamil","th":"Thai","ja":"Japanese","ko":"Korean","zh-Hans":"Chinese"}
jobs = []
for l in LANGS20:
    jobs += [gen.J(f"lab/{l}_n", "en", 18, 700, 24, mode="allo", text=NAMES[l]),
             gen.J(f"lab/{l}_t", "en", 13, 400, 18, mode="allo", text=FONTS[l][0], color="#78716C"),
             gen.J(f"lab/{l}_p", "en", 13, 600, 18, mode="allo", text=FONTS[l][1])]
for l, n in LAD_NAMES.items():
    jobs.append(gen.J(f"lab/lad_{l}", "en", 17, 700, 22, mode="allo", text=n))
jobs += [gen.J("lab/today", "en", 13, 400, 18, mode="allo", text="Today", color="#78716C"),
         gen.J("lab/prop", "en", 13, 600, 18, mode="allo", text="With B")]
lab = gen.run(jobs, "lab")
def paste(c, id, x, y, r=None):
    im = Image.open(os.path.join(R, id + ".png")).convert("RGBA")
    c.alpha_composite(im, (int((x - 4) * S), int((y - 6) * S)))
def table(langs, name):
    GAP = 18; W = 880
    H = sum(sizes[f"sheets/spec_{l}_today"][1] for l in langs) + GAP * (len(langs) - 1)
    c = Image.new("RGBA", (W * S, int(H * S)), (0, 0, 0, 0)); y = 0
    for l in langs:
        h = sizes[f"sheets/spec_{l}_today"][1]
        paste(c, f"lab/{l}_n", 0, y + 16); paste(c, f"lab/{l}_t", 0, y + 44); paste(c, f"lab/{l}_p", 0, y + 62)
        c.alpha_composite(Image.open(os.path.join(R, f"sheets/spec_{l}_today.png")), (200 * S, int(y * S)))
        white = Image.new("RGBA", (330 * S, int(h * S)), (0, 0, 0, 0))
        from PIL import ImageDraw
        ImageDraw.Draw(white).rounded_rectangle([0, 0, 330 * S - 1, int(h * S) - 1], radius=20 * S, fill=(255, 255, 255, 255))
        c.alpha_composite(white, (545 * S, int(y * S)))
        c.alpha_composite(Image.open(os.path.join(R, f"sheets/spec_{l}_rounded.png")), (545 * S, int(y * S)))
        y += h + GAP
    c.save(os.path.join(R, "sheets", name + ".png")); return [W, H]
def ladder(name):
    ROW = 40; PAIR_GAP = 16; W = 1010
    H = len(LAD_NAMES) * (ROW * 2 + PAIR_GAP) - PAIR_GAP
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0)); y = 0
    for l in LAD_NAMES:
        paste(c, f"lab/lad_{l}", 0, y + 9)
        paste(c, "lab/today", 130, y + 11); paste(c, "lab/prop", 130, y + ROW + 11)
        c.alpha_composite(Image.open(os.path.join(R, f"sheets/lad_{l}_today.png")), (250 * S, int((y - 2) * S)))
        c.alpha_composite(Image.open(os.path.join(R, f"sheets/lad_{l}_rounded.png")), (250 * S, int((y + ROW - 2) * S)))
        y += ROW * 2 + PAIR_GAP
    c.save(os.path.join(R, "sheets", name + ".png")); return [W, H]
out = {"table_left": table(LANGS20[:10], "table_left"), "table_right": table(LANGS20[10:], "table_right"), "ladder": ladder("ladder")}
json.dump(out, open(os.path.join(R, "sheets/plates.json"), "w")); print(out)
