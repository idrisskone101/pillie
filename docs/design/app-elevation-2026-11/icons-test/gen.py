"""Writes the generated icon sources into source/. Run from this folder: python3 gen.py

Seven icons are hand-written sources and are not touched here: calendar, clock, flame,
house, lock, pill, sliders. After changing or adding an icon, lint and render it with the
draw-icons CLI (--config duotone.yaml --source source), then run build_tones.py.
"""
import subprocess, math, os
HERE=os.path.dirname(os.path.abspath(__file__))
# the skill ships in this repo on the redesign branch; fall back to a user-level install
REPO_CLI=os.path.normpath(os.path.join(HERE,"../../../../.agents/skills/draw-icons/scripts/icons.js"))
CLI=REPO_CLI if os.path.exists(REPO_CLI) else os.path.expanduser("~/.claude/skills/draw-icons/scripts/icons.js")
def shape(*a):
    r=subprocess.run(["node",CLI,"shape",*map(str,a),"--config","duotone.yaml","--source","source"],capture_output=True,text=True)
    assert r.returncode==0, r.stderr+r.stdout
    return r.stdout.strip().splitlines()[-1]
def w(name, els, aliases="", waive=None):
    attrs=f' data-aliases="{aliases}"' if aliases else ""
    for k,v in (waive or {}).items(): attrs+=f' data-waive-{k}="{v}"'
    body="\n".join("  "+e for e in els)
    open(f"source/{name}.svg","w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"{attrs}>\n{body}\n</svg>\n')
P=lambda d,role=None: f'<path d="{d}"'+(f' data-role="{role}"' if role else "")+'/>'
C=lambda cx,cy,r,role=None: f'<circle cx="{cx}" cy="{cy}" r="{r}"'+(f' data-role="{role}"' if role else "")+'/>'
def body(d): return [P(d)], P(d,"silhouette")

# glyphs
w("check",[P("M5 12.5l4.5 4.5L19 7.5")],"done taken")
w("x",[P("M6 6l12 12"),P("M18 6L6 18")],"close dismiss")
w("chevron-right",[P("M9 5l7 7-7 7")])
w("chevron-left",[P("M15 5l-7 7 7 7")],"back")
w("chevron-down",[P("M5 9l7 7 7-7")])
w("arrow-right",[P("M4 12h16"),P("M13 5l7 7-7 7")],"continue next")
w("arrow-left",[P("M20 12H4"),P("M11 5l-7 7 7 7")])
w("arrow-down",[P("M12 4v16"),P("M5 13l7 7 7-7")])
w("plus",[P("M12 5v14"),P("M5 12h14")],"add")
w("minus",[P("M5 12h14")])
w("more",[C(5,12,0.75),C(12,12,0.75),C(19,12,0.75)],"ellipsis menu")
w("undo",[P("M4 9h10a5 5 0 0 1 0 10h-3"),P("M8 5L4 9l4 4")])
w("swap",[P("M4 8h14"),P("M15 5l3 3-3 3"),P("M20 16H6"),P("M9 13l-3 3 3 3")],"switch method")
w("refresh",[P("M12 5a8 8 0 1 0 8 8"),P("M9.5 2.5l2.5 2.5-2.5 2.5")],"new pack supply restock",{"gap":"the arrowhead has to sit on the arc; its inner leg is kept short"})

# bodied
LK=shape("rect",4,10,16,12)
w("lock-open",[P(LK),P("M8 10V7a4 4 0 0 1 7.464-2"),P("M12 16h.01","detail"),P(LK,"silhouette")],"unblocked open apps")
B="M6 16V11a6 6 0 0 1 12 0v5l2 2H4Z"
w("bell-off",[P("M9.7 5.45A6 6 0 0 1 18 11V13.5"),P("M6 10.5V16L4 18H13.5"),P("M12 3v2"),P("M10 22h4"),P("M4 4L20 20"),P("M6 18V11a6 6 0 0 1 12 0v7H4Z","silhouette")],"reminders off muted notifications denied",{"gap":"the slash has to cross the bell; the bell is cut back on both sides of it, and a wider cut stops reading as a bell"})
w("bell",[P(B),P("M12 3v2"),P("M10 22h4"),P(B,"silhouette")],"reminder notification")
w("alarm",[C(12,13,8),P("M5 3L2.5 5.5"),P("M19 3l2.5 2.5"),P("M12 9v4l2.5 2.5","detail"),C(12,13,8,"silhouette")],"first reminder")
S="M12 3A12 12 0 0 0 21 12A12 12 0 0 0 12 21A12 12 0 0 0 3 12A12 12 0 0 0 12 3Z"
w("sparkle",[P(S),P(S,"silhouette")],"plus premium")
pts=[]
for i in range(10):
    a=-math.pi/2+i*math.pi/5; r=10 if i%2==0 else 4.6
    pts.append(f"{12+r*math.cos(a):.3f},{12.6+r*math.sin(a):.3f}")
ST=shape("poly"," ".join(pts),"--closed","--r",1)
w("star",[P(ST),P(ST,"silhouette")],"review rating",{"angle":"a five point star has no edges on the 45 degree grid","radius":"star tips and valleys need a tighter radius than the set's corners"})
H="M12 20.571L4.464 13.036A5 5 0 1 1 12 6.5A5 5 0 1 1 19.536 13.036Z"
w("heart",[P(H),P(H,"silhouette")],"enjoying review")
PE="M4 20L5 16L16 5a2.121 2.121 0 0 1 3 3L8 19Z"
w("pencil",[P(PE),P("M14 7l3 3","detail"),P(PE,"silhouette")],"edit write messages",{"angle":"the sharpened point of the pencil is not a 45 degree line","radius":"the eraser end is a true half circle, like the pill"})
SH="M12 3L20 6V12C20 17 16.5 20 12 21.5C7.5 20 4 17 4 12V6Z"
wa={"angle":"the shield's shoulders slope gently by design"}
w("shield",[P(SH),P(SH,"silhouette")],"protection",wa)
w("shield-check",[P(SH),P("M8.5 12l2.5 2.5 4.5-4.5","detail"),P(SH,"silhouette")],"protection on",wa)
w("shield-alert",[P(SH),P("M12 8v4","detail"),P("M12 16h.01","detail"),P(SH,"silhouette")],"protection off",wa)
# shield-off (Nov 30 2026, ENG-254): the shield's outline is cut back on both sides of the same slash bell-off uses
w("shield-off",[P("M8.54 4.297L12 3L20 6V12C20 13.178 19.806 14.245 19.45 15.207"),P("M15.577 19.82C14.508 20.512 13.295 21.068 12 21.5C7.5 20 4 17 4 12V8.243"),P("M4 4L20 20"),P(SH,"silhouette")],"app blocking off not set up plus ended",{"angle":"the shield's shoulders slope gently by design","gap":"the slash has to cross the shield; the outline is cut back on both sides of it by the same amount as bell-off"})
w("check-circle",[C(12,12,10),P("M7.5 12.5l3 3 6-6","detail"),C(12,12,10,"silhouette")],"setup done")
OC=shape("poly","7.86,2 16.14,2 22,7.86 22,16.14 16.14,22 7.86,22 2,16.14 2,7.86","--closed","--r",3)
w("seal-check",[P(OC),P("M7.5 12.5l3 3 6-6","detail"),P(OC,"silhouette")],"verified granted")
w("info",[C(12,12,10),P("M12 11v5","detail"),P("M12 7h.01","detail"),C(12,12,10,"silhouette")],"how the 24 hours work")
g=[shape("rect",x,y,7,7) for x,y in [(3,3),(14,3),(3,14),(14,14)]]
w("grid",[P(d) for d in g]+[P(d,"silhouette") for d in g],"apps app blocking",{"heavy":"four app tiles is the smallest grid that reads as apps"})
PL=shape("poly","7,4 20,12 7,20","--closed")
w("play",[P(PL),P(PL,"silhouette")],"",{"angle":"a play triangle points right, its edges cannot sit on the 45 degree grid at this size"})
pa=[shape("rect",6,4,4,16),shape("rect",14,4,4,16)]
w("pause",[P(d) for d in pa]+[P(d,"silhouette") for d in pa],"paused")
PH=shape("rect",8,3,8,18)
w("phone-shake",[P(PH),P("M4 9v6"),P("M20 9v6"),P(PH,"silhouette")],"shake to take")
# tap: Idriss kept the existing hand drawing; it lives outside the set as kept/tap-hand.svg (drawn for a 1.7 line, fails the 2pt gap rule)
CH=shape("poly","3,4 21,4 21,18 11,18 7,22 7,18 3,18","--closed","--r","4,4,4,1,1,1,4")
w("chat",[P(CH),P("M8 11h.01","detail"),P("M12 11h.01","detail"),P("M16 11h.01","detail"),P(CH,"silhouette")],"reminder messages")
M="M20.36 14.06A9 9 0 1 1 13.06 3.64A7.5 7.5 0 0 0 20.36 14.06Z"
w("globe",[C(12,12,10),'<ellipse cx="12" cy="12" rx="4" ry="10" data-role="detail"/>',P("M2 12h20","detail"),C(12,12,10,"silhouette")],"language",{"heavy":"a globe needs both its meridian and its equator to read"})
BU="M8.5 14.98A6.5 6.5 0 1 1 15.5 14.98V18H8.5Z"
w("bulb",[P(BU),P("M10 22h4"),P(BU,"silhouette")],"share an idea")
FL="M5 4h14l-4 4 4 4H5Z"
w("flag",[P(FL),P("M5 3v19"),P(FL,"silhouette")],"report a problem")
CU="M5 8H16V14A5 5 0 0 1 11 19H10A5 5 0 0 1 5 14Z"
w("pause-circle",[C(12,12,10),P("M10 8.5v7","detail"),P("M14 8.5v7","detail"),C(12,12,10,"silhouette")],"break day paused")
w("x-circle",[C(12,12,10),P("M9 9l6 6","detail"),P("M15 9l-6 6","detail"),C(12,12,10,"silhouette")],"missed")

# method icons (Nov 29 2026): the Settings Method row shows the chosen method's icon (pill, patch, ring)
PT=shape("rect",3,3,18,18)
w("patch",[P(PT),P(shape("rect",8,8,8,8,2),"detail"),P(PT,"silhouette")],"method contraceptive patch")
RG="M2 12a10 8.5 0 1 0 20 0a10 8.5 0 1 0 -20 0ZM6 12a6 4.25 0 1 1 12 0a6 4.25 0 1 1 -12 0Z"
w("ring",['<ellipse cx="12" cy="12" rx="10" ry="8.5"/>','<ellipse cx="12" cy="12" rx="6" ry="4.25"/>',P(RG,"silhouette")],"method vaginal ring")
# onboarding icons (Nov 29 2026, ENG-252): the glyphs the live onboarding shows that the set did not have.
# Nine more were drawn for answer lists that no screen shows today (bolt, game, feed, hourglass, wind,
# alert, question-circle, chat-alert, face-neutral); their sources are in options/ as <name>.source.svg.
NT=shape("poly","10,17 10,4 20,4 20,17","--r",2)
w("music",[P(NT),C(7,17,3),C(17,17,3),C(7,17,3,"silhouette"),C(17,17,3,"silhouette")],"sound short video app tile")
CA=shape("poly","2,7 8,7 11,4 13,4 16,7 22,7 22,21 2,21","--closed","--r","4,1,1,1,1,4,4,4")
w("camera",[P(CA),C(12,14,3,"detail"),P(CA,"silhouette")],"photo app tile")
w("hash",[P("M9 4v16"),P("M15 4v16"),P("M4 9h16"),P("M4 15h16")],"number pill number today")
w("moon",[P(M),P(M,"silhouette")],"evening night snooze")
w("sun",[C(12,12,4),P("M12 2v2"),P("M12 20v2"),P("M2 12h2"),P("M20 12h2"),P("M4.929 4.929l1.414 1.414"),P("M17.657 17.657l1.414 1.414"),P("M4.929 19.071l1.414-1.414"),P("M17.657 6.343l1.414-1.414"),C(12,12,4,"silhouette")],"morning day",{"detail-budget":"a sun needs its eight rays to read as a sun","off-grid":"the diagonal rays sit on the same two radii as the straight ones"})
# scenery for the rehearsal's mini Home Screen
PF=shape("rect",2,4,20,16)
w("photo",[P(PF),P(shape("poly","2,16 7,11 11,15 13,13 19.5,19.5","--r",1),"detail"),P("M17 8h.01","detail"),P(PF,"silhouette")],"photos app tile")
MP=shape("poly","3,5 9,3 15,5 21,3 21,19 15,21 9,19 3,21","--closed","--r",1)
w("map",[P(MP),P("M9 3v16","detail"),P("M15 5v16","detail"),P(MP,"silhouette")],"maps app tile",{"angle":"the panels of a folded map tilt a little","radius":"the folds need a tighter radius than the set's corners"})
NO=shape("rect",3,3,18,18)
w("note",[P(NO),P("M7 8h10","detail"),P("M7 12h10","detail"),P("M7 16h5","detail"),P(NO,"silhouette")],"notes app tile")
HS=shape("poly","2,8 16,22 22,16 18,12 15,15 9,9 12,6 8,2","--closed","--r","4,4,2,2,2,2,2,2")
w("handset",[P(HS),P(HS,"silhouette")],"phone call app tile")
ND=shape("poly","16,8 13.5,13.5 8,16 10.5,10.5","--closed","--r",1)
w("compass",[C(12,12,10),P(ND,"detail"),C(12,12,10,"silhouette")],"browser app tile",{"angle":"a compass needle is a narrow diamond","radius":"the needle's points need a tighter radius than the set's corners"})
EN=shape("rect",2,5,20,14)
w("mail",[P(EN),P(shape("poly","3,6 12,15 21,6","--r",2),"detail"),P(EN,"silhouette")],"mail app tile")
HC=[shape("rect",4,14,4,7),shape("rect",16,14,4,7)]
w("headphones",[P("M4 14v-2a8 8 0 0 1 16 0v2")]+[P(d) for d in HC]+[P(d,"silhouette") for d in HC],"audio app tile")
print(len(os.listdir("source")), "sources")
