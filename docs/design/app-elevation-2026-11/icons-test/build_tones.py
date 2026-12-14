"""Builds every icon in source/ in each state colour into tones/, and the coral build into built/.

Run from this folder: python3 build_tones.py            (all icons)
                      python3 build_tones.py patch ring (only these)
                      python3 build_tones.py --check    (compare with the files on disk, write nothing)

Duotone tones draw the silhouette as a filled shape under the ink line. Line tones draw the line only.
"""
import re, sys, os, glob

TONES = {
    "coral": ("#292524", "#FFB7B2"),   # Pillie's own things
    "sage": ("#4F7A4D", "#CFE0CE"),    # done
    "amber": ("#9A5B2E", "#F6CFAE"),   # late, missed
    "lav": ("#6B6394", "#DDD8EE"),     # break
    "ink": ("#292524", None),
    "coralw": ("#FFB7B2", None),
    "sagel": ("#4F7A4D", None),
    "amberl": ("#9A5B2E", None),
    "muted": ("#A8A29E", None),
    "white": ("#FFFFFF", None),
}
ELEMENT = re.compile(r"<(?:path|circle|ellipse|rect|line|polyline|polygon)[^>]*/>")


def build(name, line, fill):
    elements = ELEMENT.findall(open(f"source/{name}.svg").read())
    silhouettes = [re.sub(r'\s*data-role="silhouette"', "", e) for e in elements if "silhouette" in e]
    strokes = [re.sub(r'\s*data-role="detail"', "", e) for e in elements if "silhouette" not in e]
    under = f'<g fill="{fill}" stroke="none">' + "".join(silhouettes) + "</g>" if fill and silhouettes else ""
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" '
        f'stroke="{line}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">{under}{"".join(strokes)}</svg>\n'
    )


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv
    names = args or sorted(os.path.basename(p)[:-4] for p in glob.glob("source/*.svg"))
    differ = 0
    for name in names:
        outputs = {f"tones/{name}-{tone}.svg": build(name, *pair) for tone, pair in TONES.items()}
        outputs[f"built/{name}.svg"] = build(name, *TONES["coral"])
        for path, svg in outputs.items():
            if check:
                if not os.path.exists(path):
                    print("missing", path); differ += 1
                elif open(path).read().strip() != svg.strip():
                    print("differs", path); differ += 1
            else:
                open(path, "w").write(svg)
    print(f"{len(names)} icons", "checked," if check else "built", f"{differ} differences" if check else "")


main()
