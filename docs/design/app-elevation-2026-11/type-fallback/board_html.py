#!/usr/bin/env python3
"""Emit the HTML snippets pasted into Paper for the ENG-250 board (table, ladder, phones)."""
import json, os, sys
from copy_table import LANGS20, NAMES, HOME, SETTINGS
HERE = os.path.dirname(os.path.abspath(__file__)); P = "paper-asset://" + os.path.join(HERE, "r")
res = json.load(open(os.path.join(HERE, "r/all.json"))); sizes = json.load(open(os.path.join(HERE, "r/sheets/sizes.json")))
F = "font-family:'Allo Variable'"
FONTS = {"ru":("Helvetica","SF Rounded"),"uk":("Helvetica","SF Rounded"),"el":("Helvetica","SF Rounded"),
 "ar":("Geeza Pro","SF Arabic Rounded"),"ur":("Noto Nastaliq Urdu","Noto Nastaliq Urdu, UI cut"),"th":("Thonburi","Thonburi, UI cut"),
 "hi":("Kohinoor Devanagari","SF Devanagari"),"mr":("Kohinoor Devanagari","SF Devanagari"),"bn":("Kohinoor Bangla","SF Bangla"),
 "gu":("Kohinoor Gujarati","SF Gujarati"),"pa":("Mukta Mahee","SF Gurmukhi"),"or":("Noto Sans Oriya","SF Odia"),
 "ta":("Tamil Sangam MN","SF Tamil"),"te":("Kohinoor Telugu","SF Telugu"),"kn":("Noto Sans Kannada","SF Kannada"),
 "ml":("Malayalam Sangam MN","SF Malayalam"),"ja":("Hiragino Sans","Hiragino Sans, UI cut"),"ko":("Apple SD Gothic Neo","Apple SD Gothic Neo, UI cut"),
 "zh-Hans":("PingFang SC","PingFang SC, UI cut"),"zh-Hant":("PingFang TC","PingFang TC, UI cut")}
def img(id, w=None, extra=""):
    """A text render. The box is the text box; the PNG carries 4/6 pt of bleed that overflows evenly."""
    r = res[id]; bw = w or r["w"]
    return (f'<div style="width:{bw:g}px;height:{r["h"]:g}px;display:flex;justify-content:center;align-items:center;flex-shrink:0{extra}">'
            f'<img src="{P}/{id}.png" style="width:{r["w"]+8:g}px;height:{r["h"]+12:g}px;flex-shrink:0"></div>')
def sheet(name):
    w, h = sizes[name]
    return f'<img src="{P}/{name}.png" style="width:{w:g}px;height:{h:g}px;flex-shrink:0">'
def table_rows(langs):
    out = []
    for l in langs:
        t, p = FONTS[l]
        out.append(f'<div layer-name="{NAMES[l]}" style="display:flex;align-items:flex-start;gap:12px;{F}">'
          f'<div style="display:flex;flex-direction:column;gap:2px;width:170px;flex-shrink:0;padding-top:14px">'
          f'<div style="{F};font-size:18px;font-weight:700;line-height:24px;color:#292524">{NAMES[l]}</div>'
          f'<div style="{F};font-size:13px;line-height:18px;color:#78716C">{t}</div>'
          f'<div style="{F};font-size:13px;font-weight:600;line-height:18px;color:#292524">{p}</div></div>'
          f'{sheet(f"sheets/spec_{l}_today")}{sheet(f"sheets/spec_{l}_rounded")}</div>')
    return "\n".join(out)
if __name__ == "__main__":
    what = sys.argv[1]
    if what == "table":
        a, b = int(sys.argv[2]), int(sys.argv[3]); print(table_rows(LANGS20[a:b]))
