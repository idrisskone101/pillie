#!/usr/bin/env python3
"""ENG-250 type study: build render jobs, run the iOS probe, compose sheets.
Usage: python3 gen.py <probe-sim binary> <AlloVariable.ttf> [simulator udid|booted]
Every glyph in r/ is drawn by CoreText inside the iOS simulator."""
import json, os, subprocess, sys, re
from copy import deepcopy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from copy_table import LANGS20, TIME, HOME, SETTINGS
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "r")
REPO = os.path.abspath(os.path.join(HERE, "../../../.."))
INK, MUTED = "#292524", "#78716C"
RTL = {"ar", "ur"}
NOTRACK = {"ar","ur","hi","mr","bn","gu","pa","or","ta","te","kn","ml","th"}

def catalog():
    d = json.load(open(os.path.join(REPO, "Pillie/Pillie/Localizable.xcstrings")))["strings"]
    def get(key, lang):
        return d[key]["localizations"][lang]["stringUnit"]["value"]
    return get
def fmt(s, *a):
    s = re.sub(r"%(\d)\$(lld|@)", lambda m: str(a[int(m.group(1)) - 1]), s)
    for x in a:
        s = re.sub(r"%(lld|@)", str(x), s, count=1)
    return s

def run(jobs, name):
    os.makedirs(OUT, exist_ok=True)
    jp = os.path.join(OUT, name + ".jobs.json")
    json.dump(jobs, open(jp, "w"), ensure_ascii=False)
    subprocess.run(["xcrun", "simctl", "spawn", UDID, PROBE, ALLO, "render", jp, OUT], check=True, stdout=subprocess.DEVNULL)
    res = {o["id"]: o for o in json.load(open(os.path.join(OUT, "out.json")))}
    os.rename(os.path.join(OUT, "out.json"), os.path.join(OUT, name + ".out.json"))
    return res

def J(id, lang, size, wght, lh, mode="rounded", text=None, spans=None, color=INK, tracking=0, maxWidth=None, align=None):
    j = dict(id=id, lang=lang, size=size, wght=wght, lineHeight=lh, mode=mode, color=color)
    if text is not None: j["text"] = text
    if spans: j["spans"] = spans
    if tracking and lang not in NOTRACK: j["tracking"] = tracking
    if maxWidth: j["maxWidth"] = maxWidth
    if align: j["align"] = align
    return j

def specimen_jobs():
    get = catalog(); jobs = []
    for l in LANGS20:
        lines = [
            (get("today.navigation.title", l), 34, 800, 42),
            (fmt(get("home.pack.title.pill", l), 17, 28), 20, 700, 26),
            (fmt(get("home.countdown.chip.due", l), TIME[l]), 16, 600, 22),
            (get("onboarding.blocking_demo.title", l), 15, 400, 22),
        ]
        for mode in ("today", "rounded"):
            for i, (t, sz, w, lh) in enumerate(lines):
                jobs.append(J(f"spec/{l}_{mode}_{i}", l, sz, w, lh, mode=mode, text=t, maxWidth=310 if i == 3 else None))
    return jobs

LADDER = ["ru", "el", "ar", "hi", "ta", "th", "ja", "ko", "zh-Hans"]
WEIGHTS = [400, 500, 600, 700, 800]
def ladder_jobs():
    get = catalog(); jobs = []
    for l in LADDER:
        for mode in ("today", "rounded"):
            for w in WEIGHTS:
                jobs.append(J(f"lad/{l}_{mode}_{w}", l, 24, w, 32, mode=mode, text=get("today.navigation.title", l)))
    return jobs

DIGITS = ["ru", "ar", "hi", "ja", "ko", "zh-Hant"]
def weightmap_jobs():
    get = catalog()
    return [J(f"wm/{l}_{w}", l, 17, w, 22, text=get("today.navigation.title", l)) for l in LANGS20 for w in WEIGHTS]

def digit_jobs():
    get = catalog(); jobs = []
    for l in DIGITS:
        t = fmt(get("home.countdown.chip.due", l), TIME[l])
        for mode in ("rounded", "roundedonly"):
            jobs.append(J(f"dig/{l}_{mode}", l, 26, 700, 34, mode=mode, text=t))
    for mode in ("rounded", "roundedonly"):
        jobs.append(J(f"dig/clock_{mode}", "ar", 54, 800, 58, mode=mode, text="8:00", align="left"))
        jobs.append(J(f"dig/clockar_{mode}", "ar", 54, 800, 58, mode=mode, text="8:00 ص"))
    return jobs

def home_jobs(l):
    h = HOME[l]; p = f"{l}/h"; rtl = l in RTL
    jobs = [
        J(p + "date", l, 15, 500, 18, text=h["date"], color=MUTED),
        J(p + "title", l, 42, 800, 48, text=h["title"], tracking=-0.02),
        J(p + "chip", l, 14, 600, 18, text=h["chip"]),
        J(p + "pack", l, 22, 700, 26, text=h["pack"], tracking=-0.01, maxWidth=262),
        J(p + "due", l, 16, 700, 20, text=h["due"]),
        J(p + "btn", l, 17, 600, 22, text=h["button"], color="#FFFFFF"),
        J(p + "block", l, 16, 400, 22, maxWidth=284, color=MUTED,
          spans=[dict(text=t, wght=600 if b else 400, color=INK if b else MUTED) for t, b in h["block"]]),
    ]
    for i, d in enumerate(h["days"]):
        today = i == 2
        jobs.append(J(f"{p}d{i}", l, 11, 700 if today else 600, 14, text=d, color=INK if today else "#2925248C", tracking=0.06, align="center"))
    return jobs

def settings_jobs_pass1(l):
    s = SETTINGS[l]; p = f"{l}/s"
    jobs = [J(p + "title", l, 42, 800, 48, text=s["title"], tracking=-0.02),
            J(p + "every", l, 14, 600, 18, text=s["every"], color="#292524B3"),
            J(p + "clock", l, 54, 800, 58, text=s["clock"], tracking=-0.02, align="left")]
    if s["marker"]: jobs.append(J(p + "marker", l, 20, 700, 24, text=s["marker"]))
    for i, t in enumerate(s["sec"]):
        jobs.append(J(f"{p}sec{i}", l, 12, 700, 16, text=t, color=MUTED, tracking=0.16 if l == "ru" else 0.06))
    cols = ["#2925244D", "#29252499", INK, "#29252499", "#2925244D"]
    for i, t in enumerate(s["ruler"]):
        jobs.append(J(f"{p}rul{i}", l, 12, 700 if i == 2 else 600, 16, text=t, color=cols[i], align="center"))
    for i, t in enumerate(s["step"]):
        jobs.append(J(f"{p}step{i}", l, 16, 600, 20, text=t, align="center"))
    for i, t in enumerate(s["vals"]):
        jobs.append(J(f"{p}val{i}", l, 15, 400, 18, text=t, color=MUTED))
    jobs.append(J(p + "app0", l, 16, 700, 20, text=s["apps"][0], maxWidth=166))
    jobs.append(J(p + "app1", l, 14, 400, 18, text=s["apps"][1], color=MUTED, maxWidth=166))
    return jobs

# label max width per settings row: inner width minus icon, gaps and the trailing control
ROW_TRAIL = {0: 8, 1: 142, 2: 142, 3: "val0", 4: "val1", 5: 52, 6: "val2", 7: "val3", 8: "val4", 9: 8, 10: 8}
def settings_jobs_pass2(l, res):
    s = SETTINGS[l]; p = f"{l}/s"; jobs = []
    for i, t in enumerate(s["rows"]):
        trail = ROW_TRAIL[i]
        inner = 312 if i in (0, 1, 2) else 308
        if isinstance(trail, str): trail = res[p + trail]["w"] + 16
        jobs.append(J(f"{p}row{i}", l, 16, 700, 20, text=t, maxWidth=int(inner - 34 - 12 - trail)))
    return jobs

if __name__ == "__main__":
    PROBE, ALLO = sys.argv[1], sys.argv[2]
    UDID = sys.argv[3] if len(sys.argv) > 3 else "booted"
    res = {}
    res.update(run(specimen_jobs(), "spec"))
    res.update(run(ladder_jobs(), "lad"))
    res.update(run(digit_jobs(), "dig"))
    res.update(run(weightmap_jobs(), "wm"))
    for l in HOME:
        res.update(run(home_jobs(l), f"home_{l}"))
        r1 = run(settings_jobs_pass1(l), f"set1_{l}"); res.update(r1)
        res.update(run(settings_jobs_pass2(l, r1), f"set2_{l}"))
    json.dump(res, open(os.path.join(OUT, "all.json"), "w"), ensure_ascii=False, indent=0)
    print("renders:", len(res))
