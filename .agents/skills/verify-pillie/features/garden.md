# Garden

The garden ships in v3 (ENG-303): it is on in every build, as the third tab, Home, History,
Garden, Settings. It is a Pillie Plus feature. With Plus, on a trial or paid, the Garden tab
(`Views/Garden/`) is a wall of shelves with five pots each, and under it a tray with the watering
can, the shears and Seeds; Home has a garden card under the pill pack, and the pill taken screen
has a seed row. Without Plus the tab stays and shows the same wall locked, with one button to get
Plus, and Home shows nothing of the garden. Settings can make it water itself or hide it; hidden
means three tabs and no card. A new garden starts with one shelf, five empty pots and 5 seeds.
Picking and the vase (ENG-296) are not built.

What it has to do in every case is the 56-row list in
[references/garden-edge-cases.md](../references/garden-edge-cases.md). The walk of those rows on
the simulator, with the flow and shot that proves each, is `docs/qa/garden-edge-case-walk.md`.

## Debug links

Debug builds only. Each is described in full further down.

| Link | What it does |
| --- | --- |
| `pillie://debug/garden?…` | Opens the Garden tab on a sample garden lived through the real rules: `log`, `days`, `missed`, `rest`, `streak`, `water`, `bare`, `cans`, `seeds`, `shelves`, `full`, `planted`, `itself`, `hidden`, `plus=off`, `break`, `patch`, `ring`, `note`, `menu`, `carry`, `rm` ("Debug link" below) |
| `pillie://debug/garden?switch=on&reset=1` | Replaces the saved garden with a new one that follows the real pill log |
| `pillie://debug/garden?switch=off` and `switch=on` | Turns the whole garden off (three tabs, no garden code runs) and on again ("The switch") |
| `pillie://debug/garden-action?pot=N&do=water\|trim\|remove\|plant_here\|plant\|step_closer` | Does to pot N what its VoiceOver action does (`garden-access.flow`) |
| `pillie://debug/plants?plant=tomato&stage=4&dry=2` and `?sheet=1&stage=4&dry=0` | The plant gallery: one plant in any state, or a batch of 24 on one screen ("Plant gallery") |
| `pillie://debug/whats-new?release=launch` | The v3 panel, whose garden tile opens the Garden tab (`features/whats-new.md`) |
| `pillie://debug/trial-clear`, `pillie://debug/trial-grant` | Plus off and on for the real garden, where `plus=off` only locks a sample (`references/state-setup.md`) |

## How it works

`Garden` (`Garden.swift`, with its value types in `GardenTypes.swift` and the 72-row plant
table in `PlantKind.swift`) holds the rules and `GardenStore` saves it. The garden keeps a
ledger of what it applied for each day, and settling works the whole log out against it, so
a day pays once and an undo or a fix in History takes back exactly what the day gave. A day
on track earns a seed (four on every seventh day in a row) and fills the can; water nobody
poured soaks in overnight. Water lifts a dry plant one step, or grows a fresh one a stage. A
missed day dries every plant above the soil one step; a break day changes nothing; four
missed days in a row kill the wall, though seeds and bulbs still underground survive. A can
bought for 10 seeds covers a missed day. A hidden garden, or one without Pillie Plus, is
frozen: days still pay seeds and nothing grows, dries or dies. A freeze takes effect before the
days are settled, so days lived frozen are never missed; a wake settles the days frozen first,
then wakes and settles today again, and freezing never takes back what today already gave
(`Garden.follow` and `Garden.setHidden`). `GardenDayWalk.swift` turns the streak walk into
garden days.

The garden settles from the pill log in `GardenFollower` (`Views/Garden/GardenFollower.swift`),
which sits behind the tabs while the switch is on, so it keeps up with the Garden pane closed:
on app open, return to the foreground, a pill logged (Home, the notification, shake to take),
an undo, a day fixed in History, yesterday caught up late, the day rolling over, and Plus
access changing. It waits for RevenueCat before it reads Plus as off. A Debug build logs each
settle's cost under category `garden`: `garden settle: 412 days, 3.2 ms, 0 changes`. `GardenScene` runs the plants: each is a `PlantRig` (`Views/Garden/Plant/`), a
tree of jointed chains with springs, drawn from the vector parts in
`Resources/GardenParts.bin` (packed from the prototype's parts by
`Pillie/scripts/garden-rig/pack-parts.py`). `Pillie/scripts/garden-rig/run.sh` proves the rig
against the prototype's engine on Linux, with no simulator.

The rules have Linux tests: `Pillie/scripts/garden-rules/run.sh` runs
`PillieTests/GardenTests.swift`, one test per rule in the garden's edge-case table and one per
debug state below, with only a Swift toolchain. Run it after any change to the rule files.
`Pillie/scripts/garden-rules/bench.sh` times a settle over 1, 3 and 10 years of log.

## The switch

The whole garden sits behind `GardenSwitch` (`Views/Garden/GardenSwitch.swift`), and the
switch is on: a Release build always has the garden and cannot turn it off. Off means three
tabs and no garden code runs, and only a Debug build can get there:
`pillie://debug/garden?switch=off`, or the developer menu's "Garden tab" switch
(`#developerGardenSwitch`). It is kept in UserDefaults, and a Debug build with nothing stored
has it on. Flows start from the default, on. Only a flow about the off state turns it off, and
it ends with `pillie://debug/garden?switch=on` (`garden-switch.flow`, `garden-pill-row.flow`,
`garden-analytics.flow`, `today-garden-card.flow`).

## The wall

`GardenLayout` is every frame on the wall, from board section 5 (`plants-r5/board/app.js`
`phA`, `wrow`, and the wall scene in `gen.py`): on a 390 pt phone a shelf row is 105 pt and a
pot 43 pt, scaled with the width, and a little smaller where that keeps four whole shelves on
screen. Past four the wall scrolls freely and opens on the lowest shelves. It ticks as each
shelf comes into view (`GardenLayout.stops`) and fades a shelf that is only partly in view
(`presence`). A shelf at least half shown takes taps and seeds, so a wall left between two
shelves still works on both edges. The app logs "shelf tick at N" for each tick. `GardenShelfPainter` draws the
board, pots and shadows with the prototype's `drawShelf`, `glow` and `drawPot` numbers. Each
shelf is clipped to the board's scene box, top shelf first, so a tall plant stands in front of
the board above and stops at the top of its box. `GardenHint` picks the one hint line from the
garden's state; `PillieTests/GardenWallTests.swift` proves it and the layout on Linux.

The hint row teaches the first days (ENG-295, board section 13), with no tutorial. With nothing
planted it reads, first match wins: "5 shelves open, Your 86 days still count" on the first visit of
a garden that began with a streak that opened shelves (`Garden.headStart`: marked on the very first
settle, read as the best streak so it counts the days since, and cleared with the new-shelf mark
when the pane is left); "Nothing to water, Plant a
seed first" while the can is full; "You’ve got 5 seeds, A daisy costs 5. Tap Seeds to shop." with seeds for
a daisy; or "Resting, Seeds planted today wait for their first water" on a day with nothing to take. With
fewer than 5 seeds, in a frozen garden, or while she holds an empty can, it reads as before
("Can’s empty", or a break day). On a worn patch or ring
day a full can reads "Can is full, Patch on, day 3 of 7" or "Ring in, day 10 of 21" with Water
all (`GardenHint.Wear`, from today's schedule: a patch counts its own week, a ring the 21 days).
`PillieTests/GardenFirstDaysTests.swift` lists every hint the row can show, each built from a
debug link, and fails when a hint has no row.

## Stepping closer (ENG-290)

A tap on a shelf brings it forward at a little over twice the size, with the tapped pot in the
middle (board section 7). `GardenCloseUp` (pure, `PillieTests/GardenCloseUpTests.swift` on
Linux) is the geometry: the close shelf's place, where it rests when slid, and the camera
between the wall and up close. `GardenCloser` is the state and the timing, from
`docs/design/MOTION.md`: touch down dips the shelf 3 percent, release grows it about the tapped
pot on Surface open while the wall and the tab capsule fade, then the shelf's name, the pot
labels, the dots and the tools fade in and rise. The arrow, a pinch or VoiceOver's escape goes
back: labels first, then the shelf shrinks home on Surface close and the wall fades back.
With Reduce Motion the two views cross-fade and nothing travels. `GardenCloserView` draws the
travelling shelf afresh at every size, so it is sharp the whole way, and the scene keeps the
resting plants' pictures that much sharper (`GardenScene.look(at:)`).

Up close a finger that lands on a plant takes hold of it and pulls it. Anywhere else, in the
air, on the pots or on the board, a drag slides the shelf point for point, giving less and less
past either end. On
release the shelf settles on the nearest pot without passing it; a flick faster than 500 pt a
second goes at least one pot on, further as a fast scroll would glide. The speed on release is the
finger's over its last tenth of a second, so a finger that stops before it lifts is not a flick
(`GardenFingerSpeed`). The wind drops while the shelf slides, as it does while the wall scrolls.
The close shelf is drawn once, as wide as the whole shelf, and a slide only moves the drawing
and the labels (`GardenSlideFollower`); once the wall has faded out under it, the wall stops
drawing.
The can pours the same way, and a tap on it still waters every plant.

- Up close: `#gardenCloserTitle` ("Shelf 2"), `#gardenCloserBack`, a label under each planted
  pot `#gardenCloserLabel0` to `4` ("Tomato, Sprout"), and `#gardenCloserDots`, whose value is
  the pot in the middle ("3/5"). The tray's `#gardenCan`, `#gardenShears` and `#gardenSeeds`
  are there. The wall's elements and the tab bar are hidden from the outline.
- `rm=1` on the debug link steps closer as with Reduce Motion until a link without it.

## Shears (ENG-291)

The shears are dragged out of the tray like the can, on the wall and up close. The blades ride
above the finger (62 pt up close, 44 on the wall) and cut the first leaf or stem they cross
(`GardenScene.moveShears`, the rig's `cut(from:to:swipe:)`). A cut falls and grows back with the
next watering of any kind: by hand, Water all, a garden that waters itself, or the pill. A move
more sideways than up that crosses a pot's soil line just above or below the soil is a cut at
the soil (`GardenShears.cutsAtSoil`, `PillieTests/GardenShearsTests.swift` on Linux): a dead
plant clears at once, a living one, or a seed not up yet, asks first in a sheet. The rest of
that drag cuts nothing. A cut never gives seeds back. Up close, with the shears in hand, the
line under the shelf's name reads "Cut at the soil to remove a plant", or "Cut at the soil to
clear the pot" when a plant on that shelf is dead. VoiceOver removes a plant with the
"Remove plant" action on `#gardenPotN` or a close-up label.

- The toast under the header is `#gardenToast`: "Cut. It grows back after the next watering."
  or "Pot cleared". It goes after about 3 s, so `wait text` for it straight after the cut.
- The sheet: "Remove this plant?", `#gardenRemoveConfirm` (Remove) and `#gardenRemoveKeep`
  (Keep it).
- Flow: `garden-shears.flow`, on `pillie://debug/garden?shelves=4&planted=20` (living plants) and
  `pillie://debug/garden?days=12&missed=4&note=0` (a dead wall, pots 0 to 2 dead). It drives the shears by point: up close two elements carry
  `#gardenShears`, and a sweep at the soil is one touch in two legs (`touch --down` steps).

## What a flow can reach

- The tab: `#tabBarGarden`. The header chip is `#gardenSeedChip`, the hint row
  `#gardenStatus` ("Can is full, Drag it to pour").
- Pots are `#gardenPot0` upward, the first shelf (the lowest) first, five to a shelf.
  A pot's label is its plant, stage and condition ("Daisy, Bud, Thirsty", "Daisy, In bloom,
  Dead"), or "Empty pot".
  While she carries a seed packet an empty pot is a button labelled "Plant Daffodil", and a
  tap on any pot drops the packet there.
- The next shelf's chip is `#gardenLockChip`: "Opens at 7 days in a row, or 15 seeds" over
  the outline above the top shelf, or "Shelf 5 opens at 60 days, or 60 seeds" pinned at the
  top when four open shelves fill the wall. The outline under it is `#gardenLockRow`
  (labelled "Shelf 2"). Both are buttons for the shelf's sheet (ENG-294), which a frozen
  garden never opens.
- The shelf's sheet, with 15 or more seeds for shelf 2: "Open shelf 2 now?", `#gardenShelfOpen`
  ("Open for 15") and `#gardenShelfWait` ("Wait"). Short of seeds: "Shelf 2", a disabled
  `#gardenShelfMissing` ("12 more seeds") and `#gardenShelfClose`. Its days left come from
  Home's streak (`PillStore.currentStreak`), not from a debug sample's log. Opening takes the
  seeds and the new shelf fades in once the sheet has gone.
- `#gardenNewShelf` ("New shelf") sits over a shelf the streak opened, until the Garden pane
  is left. A bought shelf never has it.
- On a wall that scrolls, `#gardenShelvesAbove` ("2 more shelves above") and
  `#gardenShelvesBelow` count the shelves out of view.
- The hint row's button is `#gardenWaterAll`: "Water all" while nothing is poured, "Water
  the rest" once some plants drank. It shows only when the can has water for a planted pot.
- The tray: the can is `#gardenCan`, labelled "Watering can", its value "Full", "Pouring",
  "Tomorrow", "Empty" or "Resting". A drag pours; a tap does nothing. A garden that waters itself has no
  can. `#gardenShears` is dragged out to cut (below).
  `#gardenSeeds` opens the seed menu, and holds the carried packet (labelled with its plant)
  while she plants. `#gardenCancelCarry` is the Cancel pill in the hint row, in place of Water all.
- The seed menu and planting: see "The seed menu" below.

## Debug link

`pillie://debug/garden?…` (`PillieApp.swift` hands the link to `GardenStore.open`; the query is
read by `GardenDebugLink` in `GardenDebugSamples.swift`) turns the switch on and opens the
Garden tab on a garden lived through the real rules, opened once a day, from a log pattern:

- `log=TTTMMRRT`: one letter a day, T on track, M missed, R rest. The last letter is today.
- `streak=N` is the run already going before the log's first day, so `days=0&streak=86` is a
  garden that starts on an update with an 86-day streak and today's pill not taken: it opens
  five shelves on its first settle and the hint row says so.
- Or the shorthand `days=N` (default 9), `missed=M`, `rest=K`: N days on track, M missed, then
  K rest days, at least one after missed days. `days=0` alone is a first visit.
- Every on-track day plants the first empty pot as seeds allow, and every day's water but
  today's is poured. `water=poured` pours today's too. `bare=1` plants nothing.
- `cans=N` buys up to N watering cans, as many as are on offer, on the first day after missed
  days that is not missed, with the seeds they cost added first. `MainTabs` mirrors the sample's covered days into
  `PillStore.canCoveredDays`, so Home and History bridge the real streak when the covered day
  is one the real pill log also missed (`garden-covered-day.flow`).
- `menu=1` opens the garden with the seed menu up, and `carry=<kind>` (`carry=daffodil`)
  opens it carrying that plant's packet. `carry` wins when both are given.
- Then `seeds=S` sets the seeds, `shelves=K` opens shelves (1 to 6), `full=1` opens six
  shelves and plants all thirty pots (daisy and tomato in turn, every stage in turn),
  `planted=N` plants the first N pots of the open shelves the same way,
  `itself=1` waters itself, `hidden=1` hides it and `plus=off` settles it without Plus.
- A sample whose log reaches 7 days in a row (`days=7`, and the default 9) shows shelf 2 with
  `#gardenNewShelf`, because it settles day by day. `shelves=`, `full=` and `planted=` clear
  the mark.
- `break=N` (1 to 7) makes today break day N of 7 in the hint row. A sample does not follow
  the pill log, so the hint row takes today from the sample: without `break` today has a pill
  to take, whatever the real pack says.
- `patch=D` (1 to 7) or `ring=D` (1 to 21) makes today worn day D of a patch's 7 or a ring's 21
  in the hint row. Like `break`, it is read from the sample, not the real pack.
- `note=1` forgets that "The garden dried out" was seen, so a sample with a dead plant shows it
  again. `note=0` marks it seen. Without `note` the flag is left as it is.

A sample stops following the streak until the app relaunches. `switch=on` only turns the
switch on: the real garden, following the real log. `switch=on&reset=1` also replaces the
saved garden (`garden.v2`) with a new one that follows the log again and forgets the note
(`garden.driedOutNoteSeen`), so a flow starts from a new garden. `switch=off` turns the switch off, and `switch=on` turns it back on. Open `/plus-home` first.

Each state, with what a flow can assert (the seed chip's label, pot labels by id, and the
status row's words):

| State | Link | Seed chip | Pots | Status |
| --- | --- | --- | --- | --- |
| A first visit | `pillie://debug/garden?days=0` | Seeds, 5 | Five, every one "Empty pot" | You’ve got 5 seeds, A daisy costs 5. Tap Seeds to shop. The can reads Empty |
| Updating with an 86-day streak | `pillie://debug/garden?days=0&streak=86` | Seeds, 5 | Twenty-five, every one "Empty pot", no `#gardenNewShelf` | 5 shelves open, Your 86 days still count |
| A full can and nothing planted | `pillie://debug/garden?days=1&bare=1` | Seeds, 6 | Five, every one "Empty pot" | Nothing to water, Plant a seed first |
| A first visit on a break day | `pillie://debug/garden?days=0&break=3` | Seeds, 5 | Five, every one "Empty pot" | Resting, Seeds planted today wait for their first water. The can reads Resting |
| A worn patch day | `pillie://debug/garden?days=9&patch=3` | Seeds, 2 | As nine days | Can is full, Patch on, day 3 of 7, Water all |
| A worn ring day | `pillie://debug/garden?days=9&ring=10` | Seeds, 2 | As nine days | Can is full, Ring in, day 10 of 21, Water all |
| A streak of nine days | `pillie://debug/garden?days=9` | Seeds, 2 | Ten. `#gardenPot0` "Daisy, In bloom", `#gardenPot2` "Daisy, Leaves", `#gardenPot3` "Empty pot" | Can is full |
| One missed day | `pillie://debug/garden?days=12&missed=1` | Seeds, 0 | `#gardenPot0` "Daisy, In bloom, Thirsty" | Thirsty, 1 missed day |
| Two missed days in a row | `pillie://debug/garden?days=12&missed=2` | Seeds, 0 | `#gardenPot0` "Daisy, In bloom, Wilting", `#gardenPot3` "Daisy, Sprout, Wilting" | Wilting, 2 missed days |
| Three missed days in a row | `pillie://debug/garden?days=12&missed=3` | Seeds, 0 | `#gardenPot0` "Daisy, In bloom, Dried out" | Dried out, One more missed day and they die |
| A break week | `pillie://debug/garden?days=21&rest=7` | Seeds, 0 | Fifteen. `#gardenPot5` "Daisy, Bud", `#gardenPot6` "Daisy, Sprout" | Can’s empty (no `break`, so today has a pill to take) |
| Day 3 of a break week | `pillie://debug/garden?days=21&rest=3&break=3` | Seeds, 0 | As a break week | Resting, Break day 3 of 7. Nothing dries. The can reads Resting |
| A break after missed days | `pillie://debug/garden?log=TTTTTTTTTTTTTTMMRR&break=2` | Seeds, 0 | `#gardenPot0` "Daisy, In bloom, Wilting" | Resting, Break day 2 of 7 |
| A break in the middle of missed days | `pillie://debug/garden?log=TTTTTTTTTTTTTTMMRRMR` | Seeds, 0 | `#gardenPot0` "Daisy, In bloom, Dried out", three missed days, not dead | Dried out, One more missed day and they die |
| The first day back, pill taken | `pillie://debug/garden?log=TTTTTTTTTMMT` | Seeds, 3 | `#gardenPot0` "Daisy, In bloom, Wilting" | Can is full, 2 missed days, and `#gardenBuyCan` |
| A dead wall | `pillie://debug/garden?days=12&missed=4&note=0` | Seeds, 0 | `#gardenPot0` "Daisy, In bloom, Dead" | Water no longer helps, Cut them at the soil and replant |
| A dead wall, the note owed | `pillie://debug/garden?days=12&missed=4&note=1` | Seeds, 0 | As a dead wall | The sheet `#gardenDriedOutNote` over it |
| 40 seeds | `pillie://debug/garden?seeds=40` | Seeds, 40 | As nine days | Can is full |
| Four shelves open | `pillie://debug/garden?shelves=4` | Seeds, 2 | Twenty, up to `#gardenPot19` | Can is full |
| A half-planted wall of four shelves | `pillie://debug/garden?shelves=4&planted=10` | Seeds, 2 | Twenty. `#gardenPot0` "Daisy, Seed", `#gardenPot1` "Tomato, Sprout", `#gardenPot4` "Daisy, In bloom", `#gardenPot10` "Empty pot" | Can is full |
| The shelf sheet, enough seeds | `pillie://debug/garden?days=3&seeds=16` | Seeds, 16 | Five | Can is full |
| The shelf sheet, short of seeds | `pillie://debug/garden?days=3&seeds=3` | Seeds, 3 | Five | Can is full |
| A shelf the streak opened | `pillie://debug/garden?days=7` | Seeds, 0 | Ten, `#gardenNewShelf` over shelf 2 | Can is full |
| Four shelves after a streak ended | `pillie://debug/garden?shelves=4&days=0&seeds=14` | Seeds, 14 | Twenty, every one "Empty pot", lock chip pinned | You’ve got 14 seeds |
| Five shelves open | `pillie://debug/garden?shelves=5&seeds=31` | Seeds, 31 | Twenty-five | Can is full |
| A full wall of thirty | `pillie://debug/garden?full=1` | Seeds, 2 | `#gardenPot0` "Daisy, Seed", `#gardenPot1` "Tomato, Sprout", `#gardenPot4` "Daisy, In bloom", `#gardenPot29` "Tomato, Ripe" | Can is full |
| Waters itself | `pillie://debug/garden?itself=1` | Seeds, 2 | `#gardenPot2` "Daisy, Bud" | Watered, or Watered at the time today's pill was taken. No `#gardenCan` |
| Hidden | `pillie://debug/garden?hidden=1` | No Garden tab and no Home card: the link leaves the tab on show as it is | | |
| No Pillie Plus | `pillie://debug/garden?plus=off` | Seeds, 2 | Not reachable: `GardenLockedView` replaces the wall and tray (below) | n/a |
| The real garden | `pillie://debug/garden?switch=on` | The saved garden's | The saved garden's | Follows the log |
| A new real garden | `pillie://debug/garden?switch=on&reset=1` | Seeds, 5, or 6 if today is logged | Every one "Empty pot", five unless the current streak opens more shelves | You’ve got 5 seeds, or Nothing to water once today is logged, or the shelves a streak opened (`garden-first.flow`) |

With no Pillie Plus the tab shows its own locked screen (below). A hidden garden has no
tab and no Home card (ENG-299); `MainTabs` works the tabs out from the garden store, and a link
or the Home card never selects a tab that is not shown. Settings turns it back on
(`features/settings.md`), and the wall's toast says what was saved. `GardenTests`, `GardenMissedTests` and
`GardenFirstDaysTests` build every state above from the same parser, so the table's values are proved on Linux.

## Locked (no Pillie Plus)

Every garden surface reads `GardenStore.access` (`GardenAccess`, from `GardenSwitch.isOn`,
`garden.isHidden` and `!garden.isLocked`): `.off` and `.open` show `GardenView`, `.locked` shows
`GardenLockedView` (`Views/Garden/GardenLockedView.swift`). The locked screen keeps the real
header (`#gardenSeedChip`) over her own wall exactly as she left it, dimmed and still, with no
can, shears, Seeds, or pot actions reachable. Under it, one line, `#gardenLockedLine`
("Your garden is paused until you have Pillie Plus."), and one button, `#gardenLockedButton`
("Get Pillie Plus"), which opens `PlusUpsellSheet(content: .garden)`.

- `pillie://debug/garden?days=9&plus=off`: `#gardenLockedButton`, `#gardenLockedLine`, Seeds, 2.
  No `#gardenCan`, `#gardenShears`, `#gardenSeeds`, or pot id.
- `pillie://debug/garden?days=0&plus=off`: the same locked screen over a first shelf of five
  empty pots, none of them reachable either.
- Plus back (`pillie://debug/garden?days=9`, no `plus=off`): `GardenView` again, the wall as it
  was.

## The seed menu (ENG-289)

Seeds in the tray opens the menu (`Views/Garden/SeedMenu/`, board sections 8 and 14,
`plants-r5/board/app.js` `picker`). It always opens, whatever the garden's state. It lists every
plant a batch has drawn (`PlantRecipe.drawn`) in three tabs, Flowers, Food and Herbs, each with
its count, three across, scrolling with a fade at the foot. A tile shows the plant fully grown,
drawn once by the engine (`SeedPictures`, one picture a frame, kept for the session), its name,
what it goes into the soil as, and its price. A plant she cannot afford is faded and can still
be picked. The menu opens on the first plant she can afford in the first tab that has one, and a
tab opens on its first affordable plant (`SeedCatalog`).

The footer is `SeedOffer` (`SeedMenuTypes.swift`), in this order: every pot full ("Every pot
is full", a grey "No empty pot"), no seeds at all ("No seeds yet", no button), not enough ("Costs
20. You’ve got 13.", a grey "7 more seeds"), or the plant ("Goes in as a bulb. Grown after 4
waterings.", a dark "Plant for 10"). `GardenPlanting` is the one planting state on the screen:
idle, choosing, carrying a plant, or just planted.

Plant closes the menu and she carries the packet: it waits in the tray where Seeds was, the hint
row reads the plant's name and "Drop it on an empty pot" with Cancel at its end, and every empty
pot on the shelves in view rings. She taps an empty pot, or drags the packet up to one; the ring
under her finger turns solid. An empty pot takes it: the seeds go (`Garden.plant`), the badge
"10 spent" shows over the pot for two seconds, and the hint row reads "Planted, It comes up
with the next watering" for four. A taken pot shows "This pot is taken" for two seconds and she
keeps carrying; a drop off the pots goes back to the tray. Cancel ends the carry. Nothing is
spent except by `Garden.plant`. `PillieTests/GardenSeedMenuTests.swift` proves the footer, the
opening plant, the link items and the spending rules on Linux.

What a flow can reach: `#seedMenu` (the sheet), `#seedMenuCount` ("Seeds, 13"),
`#seedTab.flowers`, `#seedTab.food` and `#seedTab.herbs` ("Flowers, 12", selected trait),
`#seedTile.<kind>` ("Daffodil, Bulb, 10 seeds", selected trait), `#seedMenuTitle` (the footer's
first line), `#seedMenuPlant` (the button, whenever there is one), `#gardenCancelCarry`,
`#gardenPotTaken` (the tip) and `#gardenSeedsSpent` (the badge).

## A watering can keeps the streak (ENG-281)

A run of one or two missed days, every one covered by a bought can, neither adds to the
streak nor ends it (`StreakWalk.bridged(_:covered:)`). Three or more never bridge. The covered
day still reads as missed everywhere but the streak: the pill log, `scheduleSnapshot`,
reminders, pack position and blocking do not change, and the garden still counts the day as
missed. History's day card for a covered missed day adds one sage line, "A watering can
covered this day." (`history.day.can_covered`), above the same buttons any missed day gets.

## Buying a watering can (ENG-293)

After a missed day the can is empty and cans are for sale, one for each missed day behind
today that no can covered (`Garden.canOffer`). A can costs 10 seeds, covers the oldest open
day and lifts every dry plant a step. It never grows a plant and never touches the pill log.
The offer lasts until the end of the first day back, so the pill can come first. Four missed
days kill the wall and nothing is for sale. A missed day lived frozen is not for sale: it dried
nothing. `CanOffer` is only the days for sale. Whether cans keep the streak is the streak's
to say, never the garden's: the garden's ledger starts on its first day and reads a day before
tracking as rest, so it cannot see the whole run. Cans keep the streak when
`PillStore.streak(alsoCovering: offer.days)` is longer than `currentStreak`.
`Garden.buyCans` buys one or two at once, saved as one change.

- While cans are for sale the hint row reads as it would (with the offer's count of missed
  days when the row is not about dry or dead plants) and its button is `#gardenBuyCan`, "Buy a
  can" with a seed and 10, in place of Water all. Not while the can is lifted or Water all
  rains. A garden that waters itself shows it the same way, with no can in the tray. When Buy
  a can took Water all's place, `#gardenStatus` carries a VoiceOver action, "Water all", that
  rains as the button would.
- Once cans cover every missed day behind today, none of it lived frozen, the can is empty and
  every living plant is fresh, the row reads "Watered" and "What you missed is covered".
- `#gardenBuyCan` opens the sheet (`GardenCanSheet`, content from the pure `GardenCanPitch`):
  title `#gardenCanSheet` ("Grab a watering can?" or "Not enough seeds yet"), the primary button
  `#gardenCanBuy`, the outlined one-can button `#gardenCanBuyOne` when two cans are on offer,
  and `#gardenCanLater` (Not now, or Close). `GardenCanPitch` takes the streak now and the
  streak with every offered day covered as plain numbers. When the second is longer, one
  missed day reads "your N days stay put" with "Buy for 10", and two read "Buy both and your N days
  stay put" with "2 cans for 20" and "1 can for 10" (or the one can and "7 more seeds" when only one
  is affordable). When it is not, three open days are the plants' last day and anything else
  is "Your streak has already ended", each with "Buy for 10". Fewer than 10 seeds: "4 more
  seeds", disabled, and the free way only while today still has a pill to take (not on a break
  or skipped day, not once today is on track).
- The sheet holds the offer it opened on. If the garden settles to another offer while it is
  open (the day rolls over, Plus lapses), it closes, and a purchase goes through only against
  the offer the sheet showed.
- A buy button closes the sheet, and the cans are bought once it has gone: the plants ease up
  a step on the wall, the seed chip counts down, a soft knock, and the toast `#gardenToast`
  reads "Your 11 days hold" when the streak after the purchase is longer than before it, else
  "A missed day is covered".
- `PillieTests/GardenCanTests.swift` proves the hint and the sheet on Linux, including logs
  lived through `GardenDay.days`, `Garden` and `StreakWalk` together (the rules package links
  `StreakWalk.swift` and `GardenDayWalk.swift`; `StreakVerdict+Snapshot.swift` stays out).
  `GardenTests` proves the rules.

| Case | Link |
| --- | --- |
| No missed day | `pillie://debug/garden?days=9` |
| One missed day | `pillie://debug/garden?days=12&missed=1&seeds=13` |
| Two missed days | `pillie://debug/garden?days=12&missed=2&seeds=22` |
| Three missed days | `pillie://debug/garden?days=12&missed=3&seeds=13` |
| Four missed days | `pillie://debug/garden?days=12&missed=4&note=0&seeds=13` |
| Not enough seeds | `pillie://debug/garden?days=12&missed=2&seeds=6` |
| Pill taken first after missed days | `pillie://debug/garden?log=TTTTTTTTTMMT&seeds=14` |
| Waters itself | `pillie://debug/garden?days=12&missed=2&itself=1&seeds=13` |
| After buying | `pillie://debug/garden?days=12&missed=1&cans=1&seeds=3` |

A sample does not follow the pill log, but the sheet and the toast ask the real log about the
streak. A link alone therefore shows "Your streak has already ended" unless the real log
missed the same days: `garden-can.flow` pairs a sample missed on November 10 with the History
board, which missed it too, to show the sheet that keeps the streak.

## After the pill (ENG-298)

On the pill taken screen (`ShakeConfirmView`), once the week shows, one white row under it says
what this pill does for the garden (board section 2): "1 seed earned" or "4 seeds earned. Nice.", then
one line, the first that holds: a new shelf is open, a can for the missed days is on sale today,
"You’ve got 6. A daisy costs 5." when no plant is alive, the garden was watered (it waters itself),
the plants are thirsty, a week in a row, or the can is full. Home works it out once as the screen
opens, before the log, by settling a copy of the garden with today counted as taken
(`GardenStore.pillRow`, the pure `GardenPillRow`). Nothing is kept. There is no row for a late
log, a frozen garden (hidden or without Plus), a pill that pays no seed (a sugar pill, today
already on track), or with the switch off; then the screen is as it was. A sample forecasts
today on track after its log, so a sample that ends on a rest day shows a row and one that ends
on track does not. The row is `#shakeGardenRow`, one button labelled "1 seed earned, The
watering can is full". A tap checks in and opens the Garden tab. Done stays, 12 pt under the
row, and the ending still confirms itself after 2.3 s.
`PillieTests/GardenPillRowTests.swift` proves every case on Linux.

| Case | Link | Row |
| --- | --- | --- |
| An ordinary day | `pillie://debug/garden?days=9&rest=1` | 1 seed earned, The can is full and ready to pour |
| Every seventh day | `pillie://debug/garden?days=20&rest=1` | 4 seeds earned. Nice., A week in a row. The can is full. |
| A shelf the streak opens | `pillie://debug/garden?log=TTTTTTR` | 4 seeds earned. Nice., A new shelf is open. More room to grow. |
| After missed days | `pillie://debug/garden?log=TTTMMR` | 1 seed earned, A can for the days you missed is on sale today |
| After a dead wall | `pillie://debug/garden?days=12&missed=4` | 1 seed earned, You’ve got 1. A daisy costs 5. |
| Waters itself | `pillie://debug/garden?days=9&rest=1&itself=1` | 1 seed earned, Your garden was watered |
| Nothing planted | `pillie://debug/garden?days=0` | 1 seed earned, You’ve got 6. A daisy costs 5. |
| Thirsty | `pillie://debug/garden?log=TTTTTTTTTTMMTR` | 1 seed earned, The can is full, and your plants are thirsty. |
| Hidden | `pillie://debug/garden?days=9&rest=1&hidden=1` | None |
| Already on track | `pillie://debug/garden?days=9` | None |

## Watering (ENG-288)

The can is poured by hand: dragged from the tray over the shelves, it pours drops that soak
into the pot under them, and a pot that soaks enough drinks one watering. Water all, the button
in the hint row, rains down every open shelf in turn, top shelf first, in about two seconds
(`GardenRain`), shelves scrolled out of view included. Each shelf's plants drink when its turn
ends, whatever the drops did, so when the rain ends the can reads "Tomorrow". If the pane
closes or the app goes to the background mid-rain, the shelves still waiting drink at once.
With Reduce Motion there is no rain and every plant drinks at once. While it rains the hint
reads "Watering" and "Shelf 2 of 4", the can reads "Pouring", and it cannot be lifted.

`GardenHint` picks the hint row from the garden and what the screen is doing: a full can
("Drag it to pour", Water all), the can lifted ("Hold it over a plant"), some plants poured
("6 plants still to go", Water the rest), rain, all watered, an empty can, missed days, a dead
wall, a break day, and a garden
that waters itself ("Watered at 8:02 AM" and "with your check-in", or not watered yet before
the pill). `PillieTests/GardenWateringTests.swift` proves every case and the rain's timing on Linux.

## Missed days (ENG-292)

The rules for drying and dying are unchanged. What changed is what the Garden tab says and
shows. `Garden.missedDays` counts the missed days behind today since the last day on track
that no can covered; breaks and frozen days pause it. `GardenHint` reads it:

- An empty can with a living plant drier than fresh: the driest plant's word ("Thirsty",
  "Wilting", "Dried out") and "1 missed day", "2 missed days" or "One more missed day and they die". On
  the first day back before the pill the count is 0 and the hint is "Today’s check-in fills it up"
  ("Today’s check-in waters it" for a garden that waters itself). The hint row's dot is amber
  (`#D08A56`) instead of green.
- A dead plant, and either no living plant or an empty can: "Water no longer helps" and "Cut
  them at the soil and replant", amber. Survivors that drank today read "All watered".
- A day with nothing to take wins over dry plants: "Resting" and "Break day 3 of 7. Nothing
  dries." on a pill break, or "Nothing dries today" on a skipped day or a patch or ring day
  off. The can reads "Resting". `GardenView` reads today from `scheduleSnapshot`; only a pill
  pack numbers its break days.
- The status and the hint share one line when they fit, else the hint goes under the status.
  Neither is cut short.
- A dead plant is drawn dead (rig dryness 4) and its pot reads "Dead".
- "The garden dried out" (`GardenDriedOutNote`, `#gardenDriedOutNote`) shows once, the first
  time the pane shows a dead plant in a garden that is not frozen. `GardenStore` keeps the
  seen flag in UserDefaults (`garden.driedOutNoteSeen`) and sets it as the sheet opens.
  `#gardenDriedOutClear` ("Clear the pots") empties every pot with a dead plant;
  `#gardenDriedOutLater` ("Not now") and a swipe down close it.

`PillieTests/GardenMissedTests.swift` proves each case on Linux.

## Plant gallery

`pillie://debug/plants?plant=tomato&stage=4&dry=2` (`Views/Developer/GardenPlantGalleryView.swift`,
also the "Plant gallery" row of the developer menu, `#developerPlantGalleryRow`) shows one
plant on a pot at any stage (0 to 4) and condition (`dry` 0 to 4, 4 is dead), with the garden
switch on or off. The pot is `#plantGalleryPot`. Its label is the plant, stage and condition
("tomato, Grown, Wilting") and its value is "Resting" once nothing has moved for a moment,
"Moving" otherwise. A drag on it is a finger, or a blade after a tap on "Shears".
`#plantGalleryWater` rains on it, and enough water grows back what was cut. Under it,
`#plantGalleryStates` is one row of the board "Every plant, every state".
The plant is chosen from the `#plantGalleryKind` menu, which lists every plant a batch has drawn.

`pillie://debug/plants?sheet=1&stage=4&dry=0` shows one batch of 24 on one screen in that one
state, five across, each labelled with its plant ("chives") and found as
`#plantGallerySheet.<kind>`. `sheet` is the batch: 1, 2 or 3. It is the sheet to hold against
section 19 of the board.

A plant is one file in `Views/Garden/Plant/Recipes/` and one line in its batch's table
(`FirstBatch.swift`, `SecondBatch.swift`, `ThirdBatch.swift`). Add it to `species` in
`Pillie/scripts/garden-rig/cases.json` and `run.sh` proves it against the prototype. Its name
is the catalog key `garden.plant.<kind>`.

`Pillie/scripts/garden-rig/check-plants.sh iris:Iris.swift` proves a few plants on their own in a
private copy, which is quicker while a recipe is being written (about 12 s a plant). A dead plant
can swing for so long that the prototype's own float32 and float64 runs part ways. `compare.mjs`
names such a case and judges it by the float64 run only (green bean and coriander have one or two).

## Not reachable on a simulator

- Haptics.
- How the plants feel under a finger. A swipe across a plant proves it bends; judge the
  feel on a phone in a Release build.

## Flows

- `garden.flow`: the tab on day 9 with a full can, Water all growing every plant,
  a garden two days missed, and German.
- `garden-closer.flow`: steps closer to the second shelf from a tap on its middle pot, slides
  to the last pot, steps back, then does the same step with `rm=1`. `01-record.mp4` and
  `02-record.mp4` hold the moves.
- `garden-closer-slide.flow`: sliding along shelf 2 up close with the frame watch on. A drag
  along the board that stops before it lifts rests on the pot it is nearest, the same drag in
  the air above the plants slides the shelf too, a flick in the air goes one pot on, then
  swipes back and forth for the frame watch. Read it with `Pillie/scripts/frame-watch.py`.
- `garden-scroll-press.flow`: two scrolls on the wall of thirty with the app log on. A scroll
  never dips a shelf, so `app.log` has no "shelf N pressed" line from them; a finger held still
  dips its shelf and steps closer (ENG-311).
- `garden-free-scroll.flow`: the wall of thirty scrolls freely (ENG-324). Two quick drags,
  top and back, log two "shelf tick" lines each; a slow drag of half a shelf leaves the wall
  between shelves, and a tap on the top shelf, a little faded, steps closer to shelf 5.
- `garden-finger.flow`: the finger up close on the tomato of shelf 2 (ENG-308). A press on a
  leaf holds it where it is, a slow drag pulls the leaf with the finger and it springs back once,
  a finger that lands in the air above the plant and moves straight down leaves the shelf where
  it was. `01-record.mp4` holds the moves;
  the shots are after each lift. Rig numbers for the same touches: `Pillie/scripts/garden-rig/touch.sh`.
- `garden-water.flow`: watering beside board section 6. The can dragged straight onto
  `#gardenPot0` with the `drag` step grows it a stage and offers Water the rest, a pot on the
  next shelf and one up close drink the same way, and the shots show the drop on each pot
  still waiting and the tick on each that drank; Water the rest rains down
  four shelves to "All watered"; an empty can dragged anyway changes nothing; a garden that
  waters itself has no can.
- `garden-wall.flow`: the wall beside board section 5. An empty first shelf with the next
  shelf outlined (`days=0`), a half-planted wall of four shelves with the lock chip pinned
  (`shelves=4&planted=10`), and a full wall of thirty with its shelf pins, scrolled up
  (`full=1`).
- `garden-frames.flow`: frames on the wall of thirty with the frame watch on: gusts at rest,
  scrolling, a finger brushed through a shelf, a step closer and back, Water all. Read it with
  `Pillie/scripts/frame-watch.py <flow folder>`. Measure an optimized build
  (`PILLIE_OPTIMIZE=1 make qa`), and compare against the base branch the same way.
- `plant-gallery.flow`: daisy and tomato at every stage and condition, a finger dragged
  across a grown daisy, a leaf cut with the shears, and water growing it back. Then the sheet
  of every drawn plant in six states, and sunflower, rose, bluebell, strawberry and pea at
  every stage and condition.
- `garden-switch.flow`: the default with no link (four tabs, Garden third), the switch off
  (three tabs, no Garden group in Settings), on again with the Garden tab open, and Settings and
  History from the four-tab bar.
- `garden-follows-log.flow`: the real garden with the Garden pane closed. A pill logged on
  Home, undone and logged again reads the same seeds; a missed day corrected in History pays
  its seed; a pill logged from the notification fills the can.
- `garden-soak.flow`: water nobody poured soaks in overnight. A daisy planted and the can
  filled on September 15, left unpoured; on the 16th it reads "Daisy, Sprout" with an empty can.
- `garden-covered-day.flow`: a can covering Nov 10 on the History board (ENG-281). The line
  shows on the 10th and not on the uncovered 4th, and Home's streak reads 11.
- `garden-states.flow`: every link in the table above opens the state it names, but for the
  missed-day rows `garden-missed.flow` covers and the first-days rows `garden-first.flow` covers.
- `garden-first.flow`: the first days beside board section 13 (ENG-295). A new real garden
  reads "You’ve got 5 seeds"; a daisy planted from Seeds into `#gardenPot2`; today's check-in fills
  the can and Water all brings up a sprout. Then an 86-day head start (`days=0&streak=86`), a
  full can with nothing planted (`days=1&bare=1`), a first visit on a break day
  (`days=0&break=3`), and a worn patch day and ring day (`days=9&patch=3`, `days=9&ring=10`).
- `garden-can.flow`: buying a can beside board section 15, on the History board's real log
  with a garden missed on November 10. Buy a can, the sheet, Buy for 10, then the plants a step
  fresher, Seeds 13 to 3, "Your 11 days hold", History's November 10 still missed with the
  can's line, and Home's streak 11. Then a two-day sheet whose days the real log took ("Your streak has already ended") and the not-enough-seeds sheet.
- `garden-missed.flow`: missed days beside board sections 10, 11, 17 and 18. One, two and
  three missed days; the dead wall with "The garden dried out", shown once and not again after
  the same link or a relaunch; Clear the pots; day 3 of a break week; a break after two missed
  days.
- `garden-shelves.flow`: shelves beside board section 16 (ENG-294). The outline opens the
  sheet that sells shelf 2 and buying it brings five pots without the new-shelf chip
  (`days=3&seeds=16`), the short sheet with 12 seeds missing (`days=3&seeds=3`), a shelf
  the streak opened with its chip (`days=7`), the pinned lock chip opening the short sheet
  after a streak ended (`shelves=4&days=0&seeds=14`), and what the sixth shelf needs
  (`shelves=5&seeds=31`).
- `garden-pill-row.flow`: the row under the week on the pill taken screen, case by case beside
  board section 2: an ordinary day, the 21st day, a shelf opened, after missed days, waters
  itself, nothing planted, hidden (no row), a tap on the row that opens the Garden tab, the real
  garden following the real log, and the switch off (no row).
- `garden-plant.flow`: the seed menu on each tab, a daffodil carried (rings) and planted for 10
  of 13 seeds, then not enough seeds, no seeds, every pot full, a packet dropped on a taken pot
  and cancelled, and the menu in German and in Arabic.
- `garden-access.flow`: the garden with no drag (ENG-300, board section 18). Each pot is one
  VoiceOver element whose actions come from `GardenPotAction.offered`: Water, Trim, Remove
  plant, Plant here (the seed menu, then straight into that pot), and Step closer on the wall.
  The simulator tools cannot press a custom action, so
  `pillie://debug/garden-action?pot=N&do=water|trim|remove|plant_here|plant|step_closer` runs
  the same `GardenView.perform`, and only when the pot offers the action. Then Reduce Motion
  (`rm=1`): Water all with no rain, plants cross-fading, and the fade up close.
- `garden-large-text.flow`: the Garden tab, the seed menu, the sheets and the Home card at the
  largest text size. Text on the wall itself (chips, labels up close) stays capped.
- `garden-locked.flow`: the locked screen with no Pillie Plus, a tap on the dimmed wall doing
  nothing, the upsell sheet, Plus coming back, and a locked garden never planted.

## Analytics (ENG-301)

The garden's 17 events, its two settings on `settings_change_saved`, and three person
properties (`garden_state`, `garden_plants_alive`, `garden_shelves_open`, also on
`app_launched`) are listed with every property in the plan,
`flower-garden/swift-port-kit/analytics.md`. `GardenStore`'s one funnel (`change`) hands every
change and every look to `GardenReport` (`Services/GardenReport.swift`), which sends each event
once and remembers what it sent under `garden.report.v1`. A debug link replaces that memory
with a baseline of the sample, so each link starts with today's once-a-day looks unsent.
`PillieTests/GardenReportTests.swift` proves the rules on Linux (`scripts/garden-rules/run.sh`);
`PillieTests/GardenAnalyticsTests.swift` proves every name and property through the client, and a
real `GardenStore`'s batches through it. `MainTabs` reports Home on screen when Home is the
selected tab in the foreground, again on a new day, never while another tab is showing.

A Debug build has no PostHog token, so each capture is logged instead, one line per event,
properties sorted, person properties after them as `$set.key=value`:

```bash
UDID=$(make -s udid)
xcrun simctl spawn "$UDID" log stream --level debug \
  --predicate 'subsystem == "com.idrisskone.pillie" AND category == "analytics"' | grep 'garden\|settings_change_saved\|app_launched'
```

```
Pillie analytics capture: garden_watered is_plus=true method=water_all plants_grew=3 plants_watered=5 surface=garden
Pillie analytics capture: settings_change_saved enabled=true is_plus=true setting=garden_hidden source=settings $set.garden_state=hidden
```

`flows/garden-analytics.flow` drives most of this walk with the log on and leaves the lines in
`app.log`. A walk that sends each event the simulator can reach once:

| Do | Sends |
| --- | --- |
| `pillie://debug/garden?days=9` (the link opens the tab from Home) | `garden_opened source=tab` |
| `#gardenWaterAll` | `garden_watered method=water_all`, and `garden_plant_grown` for a bud that blooms |
| Drag `#gardenCan` onto one pot of `pillie://debug/garden?shelves=4&planted=10`, then send the app home | `garden_watered method=pour plants_watered=1` on leaving |
| Tap a shelf | `garden_shelf_zoomed shelf=1` |
| `#gardenShears`: a swipe through leaves, then a cut at the soil and `#gardenRemoveConfirm` | `garden_plant_cut action=trim`, then `action=remove` |
| `#gardenLockChip` | `garden_shelf_offer_viewed` |
| `pillie://debug/garden?days=3&seeds=16`, `#gardenLockRow`, `#gardenShelfOpen` | `garden_shelf_unlocked method=seeds price=15` |
| `pillie://debug/garden?menu=1`, `#seedTile.daisy`, `#seedMenuPlant`, an empty pot | `garden_seed_menu_opened`, `garden_plant_planted` |
| `pillie://debug/garden?days=12&missed=2&seeds=22`, `#gardenBuyCan`, `#gardenCanBuy` | `garden_can_offer_viewed surface=garden missed_days=2`, `garden_can_bought cans=2`, `garden_condition_changed reason=can` |
| `#tabBarHome` with that garden | `home_garden_card_viewed`, `garden_can_offer_viewed surface=home` |
| Send the app home from the Garden tab and open it again | `garden_opened source=tab` |
| `#homeGardenCard` | `home_garden_card_tapped`, `garden_opened source=home_card` |
| `pillie://debug/garden?log=TTTMMR`, then take today's pill with shake and tap `#shakeGardenRow` | `garden_can_offer_viewed surface=seed_row`, `garden_opened source=seed_row` |
| `pillie://debug/garden?days=12&missed=4&note=1`, the note's button | `garden_plant_cut action=clear_dead`, one per dead plant |
| `pillie://debug/garden?days=9&plus=off`, `#gardenLockedButton` | `garden_locked_viewed had_plus=true`, `plus_upsell_viewed surface=garden` |
| Settings, `#settingsGardenWatersItselfToggle` on, then `#settingsGardenShowToggle` off | `settings_change_saved setting=garden_waters_itself`, `setting=garden_hidden`, with `$set.garden_state` |
| `pillie://debug/garden?switch=on&reset=1`, then relaunch | `garden_seeds_changed reason=start` on the first settle; `app_launched` with `$set.garden_state` |

A sample does not follow the pill log, so the events a settle sends (`reason=day`, `soaked_in`,
`garden_condition_changed reason=missed_day`, `garden_wall_died`, `reason=corrected`) need the real
garden (`switch=on`) and the real log, or a day fixed in History. `GardenReportTests` proves each.
With `switch=off` no garden line appears at all.
