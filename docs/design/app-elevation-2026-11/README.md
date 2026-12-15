# A2 redesign: design files

Working files for the A2 redesign of Home, History and Settings (Linear epic ENG-245).

Paper is the source of truth. Read boards through the Paper MCP and match them 1:1.
This folder holds what Paper cannot give you: the icon sources, the photo crops, and captures of the boards.

- Paper page: https://app.paper.design/file/01M0CY46QC0KP5Q2YY1VB87H28/p-V-0
- Specs: each child ticket of ENG-245 names its board and lists what to build.
- Branch: all redesign work targets `redesign`, never `main`.

## What is here

| Path | What it is |
|---|---|
| `A2-*.jpg` | Captures of the Paper boards, one per review round. They show how a decision was reached. When a capture and Paper disagree, Paper wins. |
| `handoff/` | The ten captures attached to ENG-245. |
| `today/` | Simulator captures of the live app, used on the Settings sub-screens board. |
| `blister-*.png`, `tile-*.png`, `halftone.png` | Circular cuts of the pack photos the app already ships, used on the pack card boards. |
| `patch-ring/` | Dish photo crops and cycle strip marks for the patch and ring Home card (ENG-249, built in ENG-267). |
| `icons-test/` | The custom icon set. See below. |
| `fonts/` | The Allo Variable font file and its license. See Type below. |
| `type-fallback/` | The non-Latin type study (ENG-250): text drawn by iOS in the simulator, and the scripts that made it. See Type below. |
| `motion/` | The playable preview behind the motion specs board (ENG-251), its layers and the frames on the board. See `motion/README.md`. |
| `onboarding-icons/` | For the board **A2 · Onboarding icons (ENG-252)**: `today/` holds simulator crops of the onboarding pieces as they ship now, `grey/` holds the tile icons in the grey line (`#78716C`) the practice run's white tiles use, `proof/` holds simulator captures from the Nov 30 proof build (the welcome lock closing, the paywalls before and after). |

## History: the month has a grabber

Decided Nov 29, 2026. The month card carries the same small grabber as the week view, under the last week and above the day card. Pull it or tap it to fold the month to the week, and again to open it. It rides with the day card and never fades. Every month state on the boards has it. `A2-history-month-grabber.jpg` shows it next to the old month. Captures taken before that date show the month without it.

## Liquid glass

Decided Nov 29, 2026. Glass is for small things that float over the screen and that you touch. Everything you read stays solid.

- **Tab capsule: dark glass.** What is under it shows through blurred, it has a thin light along its top edge, and the coral pill inside is solid and glossy.
- **The tab capsule is calmer (December 14, 2026).** Idriss asked for the older flat capsule back, with a little glass left in it. It is the system glass under a near-black tint (#1C1917 at 88%), with no drawn sheen, rim or edge light, and a flat coral pill with no gloss or shadow. The capsule keeps its size, its icons, its shadow and its motion. The held pill has no glass over it. The glass board below still draws the stronger glass.
- **Menu button on the pack card, and back and close buttons: clear glass.** Back and close stay pinned at the top with the title while the page fades out under them.
- **Not glass:** cards, rows, the time tag, the Take button, the shake screen's streak tile.
- **The time ruler in Settings has no thumb.** You drag the ruler itself under the pointer. The white circle was removed from the design.
- **The ruler is a wheel, minute by minute (December 2, 2026).** Idriss asked for finer control: one tick is now one minute, 10 points apart, with a taller tick and a label every five minutes and the tallest on the hour. The card shows about half an hour instead of four. It has no ends, glides after a flick, snaps to whole minutes and ticks under the finger. The Paper board still draws the older ten-minute ruler.

The recipes, layer by layer, and the notes for the build (system Liquid Glass where the SDK offers it, Reduce Transparency fallback) are on the Paper board **A2 · Tab capsule · liquid glass** (`A2-tab-capsule-liquid-glass.jpg`). The board **A2 · Liquid glass · four more places** (`A2-liquid-glass-four-more-places.jpg`) shows the four candidates that were considered and which were picked. Captures taken before that date show the older flat capsule, flat buttons and the ruler thumb.

How the capsule and its pill move is in `docs/design/MOTION.md` and on the board **A2 · Motion specs (ENG-251)**.

## Pack card: other packs, small phones, large text (ENG-253)

Decided Nov 30, 2026. The board **A2 · Pack card · pack sizes, small phones, large text (ENG-253)** (`A2-pack-sizes-small-phones-large-text.jpg`) shows the due card on a 21 pill pack, a 24 + 4 pack, a custom pack and a long pack, on an iPhone SE, and at the largest text size. The full rules with their numbers are in the decision comment on ENG-253.

- **The pills fill the card width and never change size for any other reason.** 38 at 375 wide, 40 at 390, 42 at 402, 46 at 430.
- **A long pack pages, four weeks at a time.** It does not scroll inside the card and it does not shrink. The pager is drawn for the coral card. The last page shows the last four weeks, so it is never a lone week.
- **At standard text sizes the Take button is always on screen.** When the card runs past the tab capsule, the button rides up inside the card and stays 10 above the capsule while the pack slides under it.
- **At the five accessibility sizes the button sits under the time, above the pack.** The time and the button label grow all the way, the title stops at 36, and the pills do not grow.

## Onboarding takes the set (ENG-252)

Decided Nov 29 and 30, 2026. Allo and the custom icons are used across the whole app, onboarding included.

- **Paywall:** the design stays as it is while its test runs. It takes Allo, and its five small symbols swap one for one.
- **Handwriting:** the handwriting font stays on the onboarding notes and the classic paywall header.
- **Shield:** left as it is.
- **Copy:** untouched everywhere.

Twelve icons were drawn for onboarding: `hash`, `sun`, `moon`, `music`, `camera`, `photo`, `map`, `note`, `handset`, `compass`, `mail`, `headphones`. The board **A2 · Onboarding icons (ENG-252)** (`A2-onboarding-icons.jpg`) shows them in their places next to today's screens, with the rules: each icon keeps the colour its symbol has today, white on coral becomes ink on coral, and sizes are 16, 20, 24 or 28. The full symbol to icon list is in the decision comment on ENG-252.

A proof build checked three things on the simulator. Its captures are in `onboarding-icons/proof/`, and the details are in the second comment on ENG-252.

- **Allo:** the font file has named weights (`AlloVariable-Regular` to `AlloVariable-Black`), so the nine Outfit names map one to one.
- **The welcome lock:** Apple's symbol effects do not apply to custom icons. The lock is drawn in code from the set's geometry and its shackle closes with a path trim, on the spring the screen already uses.
- **Review stars on the paywall:** a solid star at 12 pt, the one exception to the four sizes. The set does not have a solid star twin yet.

## The missing icons (ENG-254)

Drawn Nov 30, 2026. The board **A2 · Icon test (draw-icons)** has a section "The missing pieces" (`A2-missing-icons-eng-254.jpg`).

- **Shield-off** is new (`icons-test/source/shield-off.svg`). It is the set's shield, cut back on both sides of the same slash `bell-off` uses. Coral on the "App blocking isn't set up" strip, plain dark line on the "App blocking is off" strip that shows after Plus ends.
- **Patch and ring** were drawn Nov 29 for the Settings Method row. They are now in the full set on that board.
- **The three-dot menu** keeps today's items, order and words. Pill pack card: "Change pack type" (`pill`), then "Start new" (`refresh`). Patch and ring card: "Start new" (`refresh`). The button is `more` at 20 in the clear glass circle. It is the system menu, so the icons go in as plain line images.
- **The row of paused apps is decided (Nov 30, 2026).**
  - It shows the person's real app icons, drawn by iOS from the sealed tokens Pillie holds (FamilyControls `Label(token)`, icon only). The first four, then "+N". A picked category shows iOS's own category icon and is never opened up into its apps.
  - The tiles overlap by 10 with a 2 point gap cut out of the tile underneath. No border is painted, so the row looks the same on the dark card and on white.
  - iOS draws every icon in a 32 point box and will not draw it larger. An app icon fills about two thirds of that box, so the tile enlarges it past its own 36 point edge and clips it, and no backing shows around the icon. On the simulator iOS returns nothing and the row shows grey tiles.
  - The words count apps and categories separately: "4 apps", "1 app", "4 apps and 1 category", "4 apps and 2 categories", "2 categories". This is on every board that shows the count: the Home line under the pack (now two lines, the count on top), the Settings row (icons above the words), the App blocking card, the Pick apps row, and the onboarding line that said "Your picks".
  - The drawn music, camera, video and chat tiles are gone from Settings. They stay in the onboarding practice run.
  - `eng-254-proof/` has captures of the two Settings screens from the board and simulator captures of the proof build. The proof build is the branch `idrisskone/eng-254-proof` (debug link `pillie://debug/app-icons`); it is a test, not for merge.

## App blocking sub-screen (ENG-255)

Decided Nov 30, 2026: the draft on the Settings sub-screens board gets built. Today's sheet (`BlockedAppsEditor`) is replaced. The board **A2 · App blocking sub-screen · all states (ENG-255)** sits under the Settings sub-screens board and shows every state. `A2-app-blocking-sub-screen-eng-255.jpg` is its capture. The dimmed row at the bottom of that board is today's sheet, kept as a record. Do not build from it.

- **States.** On is the dark card with the icon row, the switch, the count and the line with the reminder time. Off is the same card in white with the icons at 45%. With nothing picked there is no switch and no Pick apps row, only the button in the card. Screen Time never asked and Screen Time refused keep today's cards, words and buttons.
- **How it opens.** As a sheet with a clear glass close button, from Settings, the Home card and Plus setup. (The board first drew a pushed screen from Settings; Idriss asked for sheets on December 2, 2026, and Supply reminder became one too.) The Settings row shows the grid icon and the count, never the app icons. Without Plus the Settings row still opens the Plus sheet.
- **What saves when.** Picks save when Apple's picker closes and the switch saves on tap. There is no Done button. Today both wait for Done.
- **Motion.** The card changes between dark and white on Standard (250 ms). The switch thumb moves on Commit. See `../MOTION.md`.
- **Words.** Counts follow the ENG-254 rule above. Four lines are new and need every language: the two on the dark card and the two on the off card. The rest is copy the app already has.

## Day one and empty states (ENG-256)

Decided Nov 30, 2026. The board **A2 · Day one and empty states (ENG-256)** sits under the App blocking board and shows Home and History for a person on their first day, for a person who starts in the middle of a pack, and on the first day after a break week. `A2-day-one-and-empty-states-eng-256.jpg` is its capture.

- **Zero is never shown.** The streak chip, the done chip, the missed chip and the "N days in a row" line each appear at 1. The break chip shows from the first day. Today's Home shows a streak of 0; that goes away.
- **The first reminder lives in the tag on the card.** Until the first reminder goes out, the white tag reads "First reminder" and the time, with the bell icon. There is no first reminder strip in the slot, and today's "Your first reminder is tonight" line and "Took it" chip are not shown. If notifications were refused, the slot shows "Reminders are off" and the tag reads "Due 8:00 AM".
- **The first day is never late.** When setup ends after the reminder time, the card stays coral and the tag reads "Due today". This follows the app's start day rule (`DoseStanding`, `PillPack.startedAt`).
- **Days before pill 1** are plain, faint (`#A8A29E`) and cannot be tapped, as in the app today. Earlier months show the "Before your first pack" card from the calendar states board.
- **Pills taken before installing are pale green.** The app backfills them as taken and starts the streak at the first check-in (`streakResetDate`). They are drawn as a run in `#E8EFE8` with numbers in `#57534E` at medium weight. Days checked in keep the full green `#CFE0CE`. Pale days can be tapped and fixed, and the done chip counts them.
- **New pack day for the pill is one tap.** The card shows the new sealed pack with pill 1 ringed, and "Take pill 1" starts the pack and takes the pill together, as decided for patch and ring in ENG-249. "Pack finished" and "Start new" no longer come first. The three-dot menu keeps "Start new".
- **A break week that has passed** is filled lavender (`#EFEDF4`, numbers `#6B6394`). A coming one stays a dashed outline. The streak carries over the break, as it does today.
- **Words.** New in every language: "Due today" and "Pill 8 counts as done" (the card for a tapped day from before Pillie, listed on the board but not drawn). The History card lines "N days in a row" (with its singular), "Pill N is due at 8:00 AM" and "Pill N taken at 8:02 AM" are on the boards and not in the app yet.
- **Not drawn:** History folded to the week on day one (the list is empty, so the card is the last thing in the white card), and patch and ring, which follow the same rules.
- **For the build to settle:** what the card shows when pill 1 of a new pack is not taken on its day. The board assumes the pack starts on the day she takes it.

## Small polish calls (ENG-257)

Decided Nov 30, 2026. The board **A2 · Small polish calls (ENG-257)** sits under the pack sizes board and shows each call before and after, with the options that were passed over. `A2-small-polish-calls-eng-257.jpg` is its capture. The States and modules board, the main Home board and the day one board now match. Captures taken before that date show the old star and the badge without its ring.

- **The star in the review button is solid coral at 16.** The old one had a dark line around a coral fill in a 14 box, and the line was lost on the dark button. The solid star is the set's star outline, filled and stroked in the same colour (`icons-test/kept/star-solid-coralw.svg`). It is kept outside the set because the tones cannot make it. The paywall's review stars (ENG-252) need the same drawing.
- **The taken badge has a 2 ring in the card's colour** (`#E8EFE8` on the sage card), the same way the tap badge is cut out of the coral card. It is not white.
- **Yesterday's missed pill cannot be tapped on Home.** A missed day stays missed there, so the card has no cue and the pill is not a button. The app today opens the day's sheet when a missed pill is tapped on Home (`onSelectMissedDay` in `HomePackCard`); the redesign's Home card drops that, and the VoiceOver hint with it.

## The icon set (`icons-test/`)

60 icons plus the kept tap hand. All geometry is original. Do not copy paths from Lucide, Feather or any other library.

| Path | What it is |
|---|---|
| `source/` | The truth. One geometry-only SVG per icon (24 grid, centrelines, roles for silhouette and detail). |
| `tones/` | Every icon in each of the ten tones, as `<name>-<tone>.svg`. These are what the boards use. `cup` is a leftover from a drawing that was dropped. It has no source and is not part of the set. |
| `built/` | Every icon in the coral tone, as `<name>.svg`. |
| `kept/` | The tap hand, kept as drawn. It is outside the set because it was drawn for a thinner line. |
| `options/` | Drawings that were tried and passed over, with their sources. Also nine icons drawn for onboarding answer lists that no screen shows today (`alert`, `bolt`, `chat-alert`, `face-neutral`, `feed`, `game`, `hourglass`, `question-circle`, `wind`), as `<name>.source.svg`. Move one into `source/` if a screen needs it. |
| `paper/`, `sheet*.svg`, `*-sheet.png` | Early look tests and overview sheets. Reference only. |
| `duotone.yaml` | The set's rules: 2 pt line, 24 grid, rounded squircle corners, round caps, 0/45/90 angles, 2 pt minimum gap. `outline.yaml` and `filled.yaml` are the same rules in the other two styles. |
| `gen.py` | Writes 53 of the sources. Seven are hand-written: calendar, clock, flame, house, lock, pill, sliders. |
| `build_tones.py` | Rebuilds `tones/` and `built/` from `source/`. |

Tones are a line colour and, for the four state tones, a fill colour:

| Tone | Line | Fill | Used for |
|---|---|---|---|
| `coral` | `#292524` | `#FFB7B2` | Pillie's own things |
| `sage` | `#4F7A4D` | `#CFE0CE` | Done |
| `amber` | `#9A5B2E` | `#F6CFAE` | Late, missed |
| `lav` | `#6B6394` | `#DDD8EE` | Break |
| `ink`, `white`, `muted`, `coralw`, `sagel`, `amberl` | line only | none | Line icons on any surface |

### Adding or changing an icon

The set is drawn with the `draw-icons` agent skill. It is in this repo at `.agents/skills/draw-icons` (Apache-2.0, copied unchanged from https://skills.ronykax.com/draw-icons, repo `ronykax/skills`), so agents that load repo skills see it. Read its `SKILL.md` before drawing.

Install its two dependencies once, from the repo root:

```bash
npm install --prefix .agents/skills/draw-icons/scripts
```

Then, from `icons-test/`:

```bash
ICONS="$(git rev-parse --show-toplevel)/.agents/skills/draw-icons/scripts/icons.js"
node "$ICONS" lint <name> --config duotone.yaml --source source
node "$ICONS" render <name> --config duotone.yaml --source source
python3 build_tones.py <name>
```

Look at the render before you use the icon. `python3 build_tones.py --check` confirms the files on disk match the sources.

Do not run the skill's `build` command here. It writes plain `currentColor` files to its own folder and is not how `tones/` and `built/` are made.

### In the app (ENG-248)

The app draws every icon with one view:

```swift
PillieIcon(_ glyph: PillieIcon.Glyph, tone: PillieIcon.Tone = .foreground, size: CGFloat = 24)

PillieIcon(.bell, tone: .coral)                 // ink line on a coral body
PillieIcon(.chevronRight, size: 16)             // line in the current foregroundStyle
PillieIcon(.starSolid, tone: .coralLine, size: 16)
```

- **Glyphs** are the file names in camel case: `bell-off` is `.bellOff`, `x` is `.x`. Two kept drawings join them: `.tapHand` and `.starSolid`.
- **Tones** are `coral`, `sage`, `amber`, `lavender` (line and fill), `ink`, `white`, `muted`, `coralLine`, `sageLine`, `amberLine` (line only, the `coralw`, `sagel`, `amberl` files) and `foreground`, which draws the line in whatever `foregroundStyle` the call site sets. Use `foreground` for theme colours such as `PillieTheme.textMuted`, the grey line on the practice run's white tiles. `PillieIcon.Tone` reads its colours from `PillieTheme.IconTone` (ENG-246).
- A glyph with no body (the arrows, `check`, `x` and the other small marks, the tap hand, the solid star) draws its line only in every tone. The solid star takes the tone's line colour, so the review star is `.starSolid` in `.coralLine`.
- **Size** is 16, 20, 24 or 28, the sizes the set is drawn for. It grows with Dynamic Type relative to body text, as the SF Symbols it replaces do. Pin it with `.dynamicTypeSize(_:)` where the layout cannot grow.
- **Right to left:** `arrow-left`, `arrow-right`, `chevron-left`, `chevron-right` and `undo` flip. Nothing else does.
- **VoiceOver** skips the icon. Put the label on the button or row that holds it.
- **Animation:** SF Symbol effects (`symbolEffect`) do not work on these images. An icon that must move (the welcome lock) is drawn in code from the source geometry, as the ENG-252 proof did.

How it is built: each icon is two black template SVGs in `Pillie/Pillie/Assets.xcassets/PillieIcons/`, the line (`<name>`) and, if the icon has a body, the silhouette (`<name>-fill`). `PillieIcon` tints and stacks them, so ten tones cost two files per icon and any colour works. Xcode compiles them into the asset catalog as vectors, so they are sharp at every size, there are no filters, and the app never reads SVG text.

To add or change an icon, draw it into `icons-test/source/` as above, then from the repo root:

```bash
make icons           # rewrites Assets.xcassets/PillieIcons and Theme/PillieIconGlyph.swift
make icons-check     # fails if the catalog and the sources disagree
```

To add a kept drawing, put it in `icons-test/kept/` and add it to `KEPT` in `Pillie/scripts/pillie-icons/build_icons.py`. A new arrow that points along the reading direction goes in `MIRRORED` there.

`pillie://debug/icons` (or Developer menu, "Icon gallery") shows every icon in every tone. `python3 Pillie/scripts/pillie-icons/compare_sim.py` checks that the two layers stack to exactly the files in `tones/`; give it the output of `make flow FLOW=icon-gallery SCALE=100%` and it also compares the simulator's pixels with them.

## Type

The boards use Allo Variable 1.101 (SIL Open Font License, from allo.joshpuckett.me, repo `joshpuckett/allo`). The font file is in `fonts/AlloVariable.ttf` with its license in `fonts/OFL.txt`. It has a `wght` axis from 100 to 900 and a `ROND` axis. ENG-247 bundles it into the app. Keep the license file next to the font wherever it goes.

### Non-Latin languages (`type-fallback/`, ENG-250)

Allo has no Cyrillic, Greek, Arabic, Indic, Thai or CJK letters. The board "A2 · Type fallback · non-Latin languages (ENG-250)" compares what iOS draws for those 20 languages today with what it draws when the rounded system font sits behind Allo. Paper cannot load Apple's hidden system fonts, so every non-Latin sample on that board is a picture drawn by CoreText inside the iOS simulator.

Decision (Nov 29, 2026): option B. Allo first, then the rounded system font at the mapped weight, then that font's own fallback list for the app language. Digits and Latin words stay in Allo. No font files are added. The build spec is in the decision comment on ENG-250. For the font each language gets, read `type-fallback/r/all.json` (`fonts` field) or run the probe, not Paper.

| Path | What it is |
|---|---|
| `probe.swift` | A command-line tool for the simulator. `report` prints which font draws each script and the stem weights. `render` draws lines of text to PNG from a jobs file. |
| `copy_table.py` | The Home and Settings strings in Russian, Arabic, Hindi and Japanese. Catalog strings where the app has them, drafts otherwise. |
| `gen.py`, `compose.py`, `plates.py` | Build the render jobs, run the probe, and stack the results into the table and weight ladder on the board. |
| `phones.py` | Sets the rendered text into the A2 Home and Settings layout with headless Chrome. `slices/` holds the 3x exports of the A2 phones it uses. |
| `r/`, `phones/` | The output. |

To run it again, from `type-fallback/`:

```bash
swiftc -O -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target arm64-apple-ios17.0-simulator probe.swift -o /tmp/probe-sim
python3 gen.py /tmp/probe-sim ../fonts/AlloVariable.ttf booted
python3 compose.py && python3 plates.py /tmp/probe-sim ../fonts/AlloVariable.ttf booted && python3 phones.py
```

