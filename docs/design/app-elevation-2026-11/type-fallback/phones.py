#!/usr/bin/env python3
"""Assemble Home and Settings in ru / ar / hi / ja for the ENG-250 board.
Graphics are 3x exports of the A2 phones in Paper (slices/), text is the iOS probe output (r/).
Layout values are the A2 board's own (read with get_jsx). Output: phones/<lang>_<screen>.png at 3x."""
import json, os, subprocess, sys
from PIL import Image
from copy_table import HOME, SETTINGS
HERE = os.path.dirname(os.path.abspath(__file__))
res = json.load(open(os.path.join(HERE, "r/all.json")))
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
os.makedirs(os.path.join(HERE, "phones"), exist_ok=True)

for name, row, col in [("popped", 1, 0), ("active", 3, 3), ("placebo", 4, 0)]:
    im = Image.open(os.path.join(HERE, f"slices/row{row}.png")); x = round(col * (318 - 40) / 6 * 3)
    im.crop((x, 0, x + 120, 120)).save(os.path.join(HERE, f"slices/tile_{name}.png"))

def T(id, w=None, style=""):
    r = res[id]; bw = w or r["w"]
    return (f'<div style="width:{bw:g}px;height:{r["h"]:g}px;display:flex;justify-content:center;align-items:center;flex-shrink:0;{style}">'
            f'<img src="r/{id}.png" style="width:{r["w"]+8:g}px;height:{r["h"]+12:g}px;flex-shrink:0"></div>')
def S(name, w, h, style=""):
    return f'<img src="slices/{name}.png" style="width:{w}px;height:{h}px;flex-shrink:0;{style}">'
HAND = ('<svg width="12" height="12" viewBox="0 0 24 24"><path d="M9 11.5V5a1.8 1.8 0 0 1 3.6 0v6m0-1.5a1.8 1.8 0 0 1 3.6 0V12m0-.5a1.8 1.8 0 0 1 3.6 0V16a6 6 0 0 1-6 6h-1.3a6 6 0 0 1-4.9-2.6L4.4 15a1.7 1.7 0 0 1 2.7-2L9 15" '
        'fill="none" stroke="#FFFFFF" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></svg>')
def tile(kind):
    t = lambda n: f'<img src="slices/tile_{n}.png" style="width:40px;height:40px;display:block">'
    if kind == "P": return t("popped")
    if kind == "A": return t("active")
    if kind == "S": return t("placebo")
    if kind == "M":
        return (f'<div style="position:relative;width:40px;height:40px">{t("active")}'
                '<div style="position:absolute;left:-2px;top:-2px;width:44px;height:44px;border-radius:999px;background:#FDFCF88C;border:1.5px dashed #29252447"></div></div>')
    return (f'<div style="position:relative;width:40px;height:40px">'
            '<div style="position:absolute;left:-3px;top:-3px;width:46px;height:46px;border-radius:999px;border:2.5px solid #292524"></div>'
            f'<div style="position:absolute;left:0;top:0">{t("active")}</div>'
            f'<div style="position:absolute;inset-inline-start:26px;top:26px;width:22px;height:22px;border-radius:999px;background:#292524;border:2px solid #FFB7B2;display:flex;align-items:center;justify-content:center">{HAND}</div></div>')
def prow(kinds): return '<div class="sb">' + "".join(tile(k) for k in kinds) + '</div>'

CSS = """*{box-sizing:border-box;margin:0;padding:0}html,body{background:transparent}
.phone{width:390px;min-height:844px;background:#FDFCF8;display:flex;flex-direction:column;overflow:hidden}
.sb{display:flex;align-items:center;justify-content:space-between}
.card{background:#FFFFFF;border:1px solid #E8EFE880;border-radius:28px;box-shadow:0 8px 15px #0000000D;display:flex;flex-direction:column}
.row{display:flex;align-items:center;justify-content:space-between;padding:18px 20px}
.lead{display:flex;align-items:center;gap:12px}.trail{display:flex;align-items:center;gap:8px}
.sec{display:flex;padding-inline-start:4px;padding-top:14px}
[dir=rtl] .flip{transform:scaleX(-1)}"""

def home(l):
    p = f"{l}/h"; d = "rtl" if l == "ar" else "ltr"
    days = "".join(f'<div style="width:40px;display:flex;justify-content:center">{T(f"{p}d{i}")}</div>' for i in range(7))
    return f"""<div class="phone" dir="{d}">
<div dir="ltr">{S("status", 390, 62, "display:block")}</div>
<div style="display:flex;flex-direction:column;gap:14px;padding:10px 20px 0">
 <div class="sb">{T(p+"date")}{S("avatar", 44, 44)}</div>
 <div class="sb">{T(p+"title")}{S("streak", 69, 42, "filter:drop-shadow(0 4px 10px #0000000D)")}</div>
</div>
<div style="display:flex;padding:14px 20px 0"><div style="display:flex;align-items:center;gap:8px;background:#FFF0ED;border-radius:999px;padding:8px 14px">{S("sparkle", 14, 14)}{T(p+"chip")}</div></div>
<div style="display:flex;flex-direction:column;flex:1;gap:20px;padding:18px 20px 0">
 <div style="background:#FFB7B2;border-radius:28px;box-shadow:0 12px 24px #F08C8647;display:flex;flex-direction:column;gap:10px;padding:16px 16px 18px">
  <div style="display:flex;align-items:flex-start;justify-content:space-between;padding:2px 2px 10px">
   <div style="display:flex;flex-direction:column;gap:3px;align-items:flex-start">{T(p+"pack")}
    <div style="display:flex;padding:7px 0 4px"><div style="display:flex;align-items:center;gap:6px;background:#FFFFFF;border-radius:999px;padding-block:6px;padding-inline:9px 13px;position:relative;inset-inline-start:-2px">{S("clock", 16, 16)}{T(p+"due")}</div></div>
   </div>{S("more", 36, 36)}
  </div>
  <div class="sb" style="padding-bottom:2px">{days}</div>
  {prow("PPPMPPP")}{prow("PPMPPPP")}{prow("PPTAAAA")}{prow("SSSSSSS")}
  <div style="display:flex;padding-top:8px"><div style="flex:1;height:54px;display:flex;align-items:center;justify-content:center;gap:10px;background:#292524;border-radius:999px">{S("check", 22, 22)}{T(p+"btn")}</div></div>
 </div>
 <div style="display:flex;align-items:center;gap:12px;padding:0 6px">{S("lock", 22, 22)}<div style="flex:1;display:flex">{T(p+"block")}</div>{S("chevron", 8, 18, "", ) .replace('style="', 'class="flip" style="')}</div>
</div>
<div class="flip">{S("tab_home", 390, 95, "display:block")}</div>
</div>"""

def settings(l):
    s = SETTINGS[l]; p = f"{l}/s"; d = "rtl" if l == "ar" else "ltr"
    chev = S("chevron", 8, 18).replace('style="', 'class="flip" style="')
    def lead(i): return f'<div class="lead">{S(f"icon{i}", 22, 22)}{T(f"{p}row{i}")}</div>'
    def val(i, v): return f'<div class="row" style="{"" if i in (3, 7) else "border-top:1px solid #F0EEEA"}">{lead(i)}<div class="trail">{T(f"{p}val{v}")}{chev}</div></div>'
    def step(i, k, extra): return (f'<div class="row" style="padding:14px 16px 14px 20px;padding-inline:20px 16px;{extra}">{lead(i)}'
        f'<div style="display:flex;align-items:center;gap:4px">{S("minus", 34, 34)}{T(f"{p}step{k}", 66)}{S("plus", 34, 34)}</div></div>')
    clock = [T(p + "clock")] + ([T(p + "marker")] if s["marker"] else [])
    if l == "hi": clock.reverse()
    ruler = "".join(f'<div style="width:40px;display:flex;justify-content:center">{T(f"{p}rul{i}")}</div>' for i in range(5))
    knob = 94 if d == "rtl" else 170
    return f"""<div class="phone" dir="{d}">
<div dir="ltr">{S("status2", 390, 62, "display:block")}</div>
<div style="display:flex;padding:68px 20px 0">{T(p+"title")}</div>
<div style="display:flex;flex-direction:column;gap:12px;padding:22px 20px 28px">
 <div class="sec" style="padding-top:0">{T(p+"sec0")}</div>
 <div style="background:#FFB7B2;border-radius:28px;box-shadow:0 12px 24px #F08C8647;display:flex;flex-direction:column;gap:16px;padding:20px">
  <div style="display:flex;flex-direction:column;align-items:center;gap:2px">{T(p+"every")}<div style="display:flex;align-items:baseline;gap:6px">{"".join(clock)}</div></div>
  <div style="display:flex;flex-direction:column;gap:6px;position:relative">
   {S("ticks", 310, 40, "display:block")}<div class="sb">{ruler}</div>
   <img src="slices/pointer.png" style="position:absolute;left:148px;top:-12px;width:14px;height:9px">
   <div style="position:absolute;left:{knob}px;top:2px;width:46px;height:46px;border-radius:999px;background:#FFFFFF66;border:1.5px solid #FFFFFFD9"></div>
  </div>
 </div>
 <div class="sec">{T(p+"sec1")}</div>
 <div class="card">
  <div class="row" style="padding-inline:20px 16px;border-bottom:1px solid #F5F5F4">{lead(0)}{chev}</div>
  {step(1, 0, "")}{step(2, 1, "border-top:1px solid #F0EEEA")}
 </div>
 <div class="sec">{T(p+"sec2")}</div>
 <div class="card">{val(3, 0)}{val(4, 1)}
  <div class="row" style="padding-block:14px;border-top:1px solid #F0EEEA">{lead(5)}{S("toggle", 52, 32).replace('style="', 'class="flip" style="')}</div>{val(6, 2)}
 </div>
 <div class="sec">{T(p+"sec3")}</div>
 <div class="card" style="flex-direction:row;align-items:center;gap:14px;padding:16px 20px">{S("apps", 116, 38)}<div style="display:flex;flex-direction:column;flex:1;gap:1px;align-items:flex-start">{T(p+"app0")}{T(p+"app1")}</div>{chev}</div>
 <div class="sec">{T(p+"sec4")}</div>
 <div class="card">{val(7, 3)}{val(8, 4)}
  <div class="row" style="border-top:1px solid #F0EEEA">{lead(9)}{chev}</div><div class="row" style="border-top:1px solid #F0EEEA">{lead(10)}{chev}</div>
 </div>
</div>
<div class="flip">{S("tab_settings", 390, 95, "display:block")}</div>
</div>"""

def shoot(name, body):
    html = os.path.join(HERE, f"phones/{name}.html"); png = os.path.join(HERE, f"phones/{name}.png")
    open(html, "w").write(f'<!doctype html><meta charset="utf-8"><base href="file://{HERE}/"><style>{CSS}</style>{body}')
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=3", "--default-background-color=00000000",
                    "--window-size=390,2200", f"--screenshot={png}", "file://" + html], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    im = Image.open(png); box = im.getbbox(); im = im.crop((0, 0, 1170, box[3])); im.save(png)
    os.remove(html); return [390, im.height / 3]
if __name__ == "__main__":
    out = {}
    for l in HOME:
        out[f"{l}_home"] = shoot(f"{l}_home", home(l)); out[f"{l}_settings"] = shoot(f"{l}_settings", settings(l))
    json.dump(out, open(os.path.join(HERE, "phones/sizes.json"), "w")); print(out)
