# Motion specs (ENG-251)

The app's motion language is in `docs/design/MOTION.md`. This folder is its worked example: how four movements of the A2 redesign run: the card growing into the shake screen and back, the coral pill in the tab capsule, the History month folding to a week, and the Home card changing colour.

The spec is the Paper board **A2 · Motion specs (ENG-251)** on the App elevation page. Read the numbers there.
This folder holds the playable preview the board's frames were captured from.

| Path | What it is |
|---|---|
| `motion-preview.html` | The preview, one self-contained file. Not in git: run `python3 build.py` to make it, then open it in a browser. Play each movement at full speed or slowed down, scrub it, drag the calendar, switch Reduce Motion on. |
| `preview.src.html` | The source. Geometry, springs and every timing are in its script: `S` holds the movements, `SCENES` the timelines shown beside the phone. |
| `layers/` | 3x exports of single layers of the A2 phones (Home, Shake, History, Settings), taken from Paper. |
| `frames/` | The frames placed on the board. Each is the preview at one time. Not in git: `python3 frames.py` renders them. |
| `build.py` | Inlines the layers into `motion-preview.html`. Needs nothing installed. With `fontTools` it also embeds a Latin subset of Allo. |
| `frames.py`, `capture.sh` | Render `frames/` with headless Chrome. |
| `sheet.py` | A contact sheet of one movement, for checking a change. |

## Changing a number

```bash
python3 build.py
python3 frames.py
```

Then place the new frames on the board. Paper keeps the first image it imported from a path, so import changed frames from a copy at a new path.

`capture.sh` passes `--run-all-compositor-stages-before-draw`. Without it Chrome sometimes screenshots before every tile is painted and leaves blank patches.

Query hooks, for captures: `?bare=1&scene=open&t=120&rm=0` shows only the phone, at that movement and time. Scene names are the keys of `SCENES`.

## What the preview is not

It is a browser. The springs are the SwiftUI formulas (`response`, `dampingFraction`) and the timings are exact, but feel is judged on a phone in a Release build. Treat the new springs as a starting point.
The shake screen's done state (counter, confetti, the hold before it closes) is not drawn. The preview swaps in the popped blister and starts the return.
