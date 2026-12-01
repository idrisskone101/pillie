#!/usr/bin/env python3
"""Prove PillieIcon draws the design's tone SVGs.

Usage:
    python3 Pillie/scripts/pillie-icons/compare_sim.py                 # layers check only
    python3 Pillie/scripts/pillie-icons/compare_sim.py FLOW_OUT [OUT]  # plus the simulator shots

1. Layers (no simulator): for every icon and tone, tint the generated line and fill
   assets, stack them the way PillieIcon does, and compare with the tone SVG from
   `icons-test/tones/`. Both sides go through rsvg-convert, so any difference is the
   split itself.
2. Simulator: FLOW_OUT is the output of `make flow FLOW=icon-gallery SCALE=100%`. Each
   `NN-tone-<case>.png` holds that tone's grid (`#icon-grid-<case>`, 8 per row, 40 point
   cells, icon 24 in the middle). Every cell is cropped at 3x and compared with the tone
   SVG drawn by rsvg-convert at 72 px on the same surface. CoreSVG and rsvg antialias
   edges differently, so edge pixels differ by a little; shapes, colours and weights
   must not. Writes a side-by-side sheet per tone into OUT (default FLOW_OUT/compare).

Needs rsvg-convert, Pillow and numpy.
"""

import io
import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
SET = ROOT / "docs/design/app-elevation-2026-11/icons-test"
CATALOG = ROOT / "Pillie/Pillie/Assets.xcassets/PillieIcons"
GLYPHS = ROOT / "Pillie/Pillie/Theme/PillieIconGlyph.swift"
SCALE = 3

# Swift tone case -> (tones/ suffix, line, fill, surface). Surfaces match ToneGrid.
TONES = {
    "coral": ("coral", "#292524", "#FFB7B2", "#FDFCF8"),
    "sage": ("sage", "#4F7A4D", "#CFE0CE", "#FDFCF8"),
    "amber": ("amber", "#9A5B2E", "#F6CFAE", "#FDFCF8"),
    "lavender": ("lav", "#6B6394", "#DDD8EE", "#FDFCF8"),
    "ink": ("ink", "#292524", None, "#FDFCF8"),
    "white": ("white", "#FFFFFF", None, "#292524"),
    "muted": ("muted", "#A8A29E", None, "#FDFCF8"),
    "coralLine": ("coralw", "#FFB7B2", None, "#292524"),
    "sageLine": ("sagel", "#4F7A4D", None, "#FDFCF8"),
    "amberLine": ("amberl", "#9A5B2E", None, "#FDFCF8"),
    "foreground": (None, "#78716C", None, "#FDFCF8"),  # PillieTheme.textMuted, set on the grid
}


def glyph_names():
    """Asset names in Glyph.allCases order."""
    names = []
    for case, raw in re.findall(r"^\s+case (\w+)(?: = \"([\w-]+)\")?$", GLYPHS.read_text(), re.M):
        names.append(raw or case)
    return names


def render(svg, px=24 * SCALE):
    png = subprocess.run(
        ["rsvg-convert", "-w", str(px), "-h", str(px)], input=svg.encode(), capture_output=True, check=True
    ).stdout
    return np.asarray(Image.open(io.BytesIO(png)).convert("RGBA"), dtype=np.float64) / 255


def rgb(hex_color):
    return np.array([int(hex_color[i : i + 2], 16) for i in (1, 3, 5)], dtype=np.float64) / 255


def over(top, bottom_rgb):
    a = top[..., 3:4]
    return top[..., :3] * a + bottom_rgb * (1 - a)


def tint(mask_rgba, color):
    out = np.zeros_like(mask_rgba)
    out[..., :3] = rgb(color)
    out[..., 3] = mask_rgba[..., 3]
    return out


def stacked(name, line, fill, surface):
    """What PillieIcon draws: the tinted fill layer, then the tinted line layer, on the surface."""
    base = np.broadcast_to(rgb(surface), (24 * SCALE, 24 * SCALE, 3)).copy()
    fill_svg = CATALOG / f"{name}-fill.imageset/{name}-fill.svg"
    if fill and fill_svg.exists():
        base = over(tint(render(fill_svg.read_text()), fill), base)
    return over(tint(render((CATALOG / f"{name}.imageset/{name}.svg").read_text()), line), base)


def reference(name, tone):
    """The design's drawing of this icon in this tone, on the tone's surface."""
    suffix, line, fill, surface = TONES[tone]
    path = SET / "tones" / f"{name}-{suffix}.svg"
    if suffix and path.exists():
        svg = path.read_text()
    else:
        # Kept drawings have one colour, and `foreground` has no file: draw the line
        # source in the tone's line colour, which is how the design colours a line tone.
        svg = (CATALOG / f"{name}.imageset/{name}.svg").read_text().replace("#000000", line)
    return over(render(svg), rgb(surface))


def stats(a, b):
    d = np.abs(a - b) * 255
    return d.mean(), d.max(), (d.max(axis=2) > 40).mean() * 100


def check_layers(names):
    worst = 0.0
    for tone, (suffix, line, fill, surface) in TONES.items():
        if suffix is None:
            continue
        for name in names:
            if not (SET / "tones" / f"{name}-{suffix}.svg").exists():
                continue
            mean, peak, _ = stats(stacked(name, line, fill, surface), reference(name, tone))
            worst = max(worst, peak)
            if peak > 2:
                print(f"layers differ: {name} {tone} mean {mean:.2f} max {peak:.0f}")
    print(f"layers: {len(names)} icons x {sum(1 for t in TONES.values() if t[0])} tones, largest channel difference {worst:.0f}/255")
    return worst <= 2


def grid_frame(ax_path, tone):
    def walk(node):
        if isinstance(node, dict):
            if node.get("AXUniqueId") == f"icon-grid-{tone}":
                return node.get("frame")
            for child in node.get("children", []):
                found = walk(child)
                if found:
                    return found
        elif isinstance(node, list):
            for child in node:
                found = walk(child)
                if found:
                    return found
        return None

    return walk(json.loads(ax_path.read_text()))


def check_sim(names, flow_out, out):
    out.mkdir(parents=True, exist_ok=True)
    report, ok = [], True
    for tone in TONES:
        shots = sorted(flow_out.glob(f"*-tone-{tone}.png"))
        if not shots:
            print(f"sim: no shot for {tone}")
            ok = False
            continue
        shot = shots[-1]
        frame = grid_frame(shot.with_suffix(".ax.json"), tone)
        image = np.asarray(Image.open(shot).convert("RGB"), dtype=np.float64) / 255
        if not frame or image.shape[1] < 1000:
            print(f"sim: {shot.name} has no grid frame or is not full size (run with SCALE=100%)")
            ok = False
            continue
        x0, y0 = frame["x"], frame["y"]
        if x0 != int(x0) or y0 != int(y0):
            print(f"sim: {tone} grid sits at a fractional point ({x0}, {y0}); crops are rounded")
        rows, worst_mean, worst_off = [], 0.0, 0.0
        for i, name in enumerate(names):
            px = round((x0 + 40 * (i % 8) + 8) * SCALE)
            py = round((y0 + 40 * (i // 8) + 8) * SCALE)
            sim = image[py : py + 72, px : px + 72]
            ref = reference(name, tone)
            mean, peak, off = stats(sim, ref)
            worst_mean, worst_off = max(worst_mean, mean), max(worst_off, off)
            report.append(f"{tone}\t{name}\t{mean:.2f}\t{peak:.0f}\t{off:.2f}")
            diff = np.clip(np.abs(sim - ref) * 4, 0, 1)
            rows.append(np.concatenate([sim, ref, diff], axis=1))
        sheet = [np.concatenate(rows[i : i + 4] + [np.ones((72, 216, 3))] * (4 - len(rows[i : i + 4])), axis=1)
                 for i in range(0, len(rows), 4)]
        Image.fromarray((np.concatenate(sheet, axis=0) * 255).astype(np.uint8)).save(out / f"{tone}.png")
        passed = worst_mean < 3 and worst_off < 3
        ok &= passed
        print(f"sim {tone:<10} worst mean {worst_mean:.2f}/255, worst share of pixels off by >40: {worst_off:.2f}%  {'ok' if passed else 'FAIL'}")
    (out / "report.tsv").write_text("tone\ticon\tmean\tmax\tpct_over_40\n" + "\n".join(report) + "\n")
    print(f"sim: sheets (simulator | design | difference x4) and report.tsv in {out}")
    return ok


def main():
    names = glyph_names()
    ok = check_layers(names)
    if len(sys.argv) > 1:
        flow_out = Path(sys.argv[1])
        ok &= check_sim(names, flow_out, Path(sys.argv[2]) if len(sys.argv) > 2 else flow_out / "compare")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
