#!/usr/bin/env python3
"""Builds motion-preview.html from preview.src.html by inlining every {{path}} asset as a data URI.

Run from this folder: python3 build.py
The font is subset to Latin with fontTools when it is installed. Without it the page falls back to the system rounded font.
"""
import base64, io, mimetypes, pathlib, re

here = pathlib.Path(__file__).parent
src = (here / "preview.src.html").read_text()

def data_uri(rel: str) -> str:
    p = (here / rel).resolve()
    mime = mimetypes.guess_type(p.name)[0] or "application/octet-stream"
    return f"data:{mime};base64,{base64.b64encode(p.read_bytes()).decode()}"

def font_face() -> str:
    try:
        from fontTools import subset
        from fontTools.ttLib import TTFont
    except ImportError:
        return ""
    font = TTFont(here / "../fonts/AlloVariable.ttf")
    opts = subset.Options(); opts.layout_features = ["*"]; opts.flavor = "woff2"
    sub = subset.Subsetter(opts); sub.populate(unicodes=list(range(0x20, 0x7F)) + [0xD7, 0xB7]); sub.subset(font)
    buf = io.BytesIO()
    try:
        font.flavor = "woff2"; font.save(buf); fmt = "woff2"
    except Exception:
        font.flavor = None; buf = io.BytesIO(); font.save(buf); fmt = "truetype"
    b64 = base64.b64encode(buf.getvalue()).decode()
    return f'@font-face{{font-family:"Allo Variable";src:url(data:font/{fmt};base64,{b64}) format("{fmt}");font-weight:100 900;font-display:swap}}'

out = re.sub(r"\{\{([^}]+)\}\}", lambda m: data_uri(m.group(1)), src).replace("/*FONT*/", font_face())
(here / "motion-preview.html").write_text(out)
print(f"motion-preview.html {len(out) / 1e6:.1f} MB")
