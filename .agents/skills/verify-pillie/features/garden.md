# Garden

The Garden tab (`Views/Garden/`): a wall of shelves with five pots each, and under it a tray with
the watering can, the shears and Seeds.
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

The whole garden sits behind `GardenSwitch` (`Views/Garden/GardenSwitch.swift`). Off means
three tabs and no garden code runs. A Release build has it off until ENG-303. In a Debug
build the debug link below turns it on, `pillie://debug/garden?switch=off` turns it off, and
the developer menu has a "Garden tab" switch (`#developerGardenSwitch`). It is kept in
UserDefaults, so it stays as the last flow left it: end a garden flow with `switch=off`.
With it on the bar reads Home, History, Garden, Settings.

## The wall

`GardenLayout` is every frame on the wall, from board section 5 (`plants-r5/board/app.js`
`phA`, `wrow`, and the wall scene in `gen.py`): on a 390 pt phone a shelf row is 105 pt and a
pot 43 pt, scaled with the width, and a little smaller where that keeps four whole shelves on
screen. Past four the wall scrolls, opens on the lowest shelves, rests on whole shelves
(`restingOffset`) and hides a shelf that is only partly in view. `GardenShelfPainter` draws the
board, pots and shadows with the prototype's `drawShelf`, `glow` and `drawPot` numbers. Each
shelf is clipped to the board's scene box, top shelf first, so a tall plant stands in front of
the board above and stops at the top of its box. `GardenHint` picks the one hint line from the
garden's state; `PillieTests/GardenWallTests.swift` proves it and the layout on Linux.

## What a flow can reach

- The tab: `#tabBarGarden`. The header chip is `#gardenSeedChip`, the hint row
  `#gardenStatus` ("Can is full, Drag it to pour").
- Pots are `#gardenPot0` upward, the first shelf (the lowest) first, five to a shelf.
  A pot's label is its plant, stage and condition ("Daisy, Bud, Thirsty"), or "Empty pot".
  While she carries a seed packet an empty pot is a button labelled "Plant Daffodil", and a
  tap on any pot drops the packet there.
- The next shelf's chip is `#gardenLockChip`: "Opens at 7 days in a row, or 15 seeds" over
  the outline above the top shelf, or "Shelf 5 opens at 60 days, or 60 seeds" pinned at the
  top when four open shelves fill the wall. It does nothing yet (ENG-294).
- On a wall that scrolls, `#gardenShelvesAbove` ("2 more shelves above") and
  `#gardenShelvesBelow` count the shelves out of view.
- The tray: the can is `#gardenCan`. A tap waters every plant at once, and a drag pours.
  Its value is the status. `#gardenShears` is there and does nothing yet (ENG-291).
  `#gardenSeeds` opens the seed menu, and holds the carried packet (labelled with its plant)
  while she plants. `#gardenCancelCarry` is the Cancel pill at the end of the hint row.
- The seed menu and planting: see "The seed menu" below.

## Debug link

`pillie://debug/garden?…` (`PillieApp.swift` hands the link to `GardenStore.open`; the query is
read by `GardenDebugLink` in `GardenDebugSamples.swift`) turns the switch on and opens the
Garden tab on a garden lived through the real rules, opened once a day, from a log pattern:

- `log=TTTMMRRT`: one letter a day, T on track, M missed, R rest. The last letter is today.
- Or the shorthand `days=N` (default 9), `missed=M`, `rest=K`: N days on track, M missed, then
  K rest days, at least one after missed days. `days=0` alone is a first visit.
- Every on-track day plants the first empty pot as seeds allow, and every day's water but
  today's is poured. `water=poured` pours today's too.
- `cans=N` buys N watering cans on the first day back from missed days. Nothing is planted
  before that day, so the seeds are there. `MainTabs` mirrors the sample's covered days into
  `PillStore.canCoveredDays`, so Home and History bridge the real streak when the covered day
  is one the real pill log also missed (`garden-covered-day.flow`).
- `menu=1` opens the garden with the seed menu up, and `carry=<kind>` (`carry=daffodil`)
  opens it carrying that plant's packet. `carry` wins when both are given.
- Then `seeds=S` sets the seeds, `shelves=K` opens shelves (1 to 6), `full=1` opens six
  shelves and plants all thirty pots (daisy and tomato in turn, every stage in turn),
  `planted=N` plants the first N pots of the open shelves the same way,
  `itself=1` waters itself, `hidden=1` hides it and `plus=off` settles it without Plus.

A sample stops following the streak until the app relaunches. `switch=on` only turns the
switch on: the real garden, following the real log. `switch=on&reset=1` also replaces the
saved garden (`garden.v2`) with a new one that follows the log again, so a flow starts from a
new garden. `switch=off` turns the switch off. Open `/plus-home` first.

Each state, with what a flow can assert (the seed chip's label, pot labels by id, and the
status row's words):

| State | Link | Seed chip | Pots | Status |
| --- | --- | --- | --- | --- |
| A first visit | `pillie://debug/garden?days=0` | Seeds, 5 | Five, every one "Empty pot" | Can is empty |
| A streak of nine days | `pillie://debug/garden?days=9` | Seeds, 2 | Ten. `#gardenPot0` "Daisy, In bloom", `#gardenPot2` "Daisy, Leaves", `#gardenPot3` "Empty pot" | Can is full |
| Two missed days in a row | `pillie://debug/garden?days=12&missed=2` | Seeds, 0 | `#gardenPot0` "Daisy, In bloom, Wilting", `#gardenPot3` "Daisy, Sprout, Wilting" | Can is empty |
| A break week | `pillie://debug/garden?days=21&rest=7` | Seeds, 0 | Fifteen. `#gardenPot5` "Daisy, Bud", `#gardenPot6` "Daisy, Sprout" | Can is empty |
| A break in the middle of missed days | `pillie://debug/garden?log=TTTTTTTTTTTTTTMMRRMR` | Seeds, 0 | `#gardenPot0` "Daisy, In bloom, Dried out", three missed days, not dead | Can is empty |
| The first day back, pill taken | `pillie://debug/garden?log=TTTTTTTTTMMT` | Seeds, 3 | `#gardenPot0` "Daisy, In bloom, Wilting" | Can is full |
| A dead wall | `pillie://debug/garden?days=12&missed=4` | Seeds, 0 | `#gardenPot0` "Daisy, In bloom, Dried out" (dead is drawn dried) | Can is empty |
| 40 seeds | `pillie://debug/garden?seeds=40` | Seeds, 40 | As nine days | Can is full |
| Four shelves open | `pillie://debug/garden?shelves=4` | Seeds, 2 | Twenty, up to `#gardenPot19` | Can is full |
| A half-planted wall of four shelves | `pillie://debug/garden?shelves=4&planted=10` | Seeds, 2 | Twenty. `#gardenPot0` "Daisy, Seed", `#gardenPot1` "Tomato, Sprout", `#gardenPot4` "Daisy, In bloom", `#gardenPot10` "Empty pot" | Can is full |
| A full wall of thirty | `pillie://debug/garden?full=1` | Seeds, 2 | `#gardenPot0` "Daisy, Seed", `#gardenPot1` "Tomato, Sprout", `#gardenPot4` "Daisy, In bloom", `#gardenPot29` "Tomato, Ripe" | Can is full |
| Waters itself | `pillie://debug/garden?itself=1` | Seeds, 2 | `#gardenPot2` "Daisy, Bud" | All watered |
| Hidden | `pillie://debug/garden?hidden=1` | Seeds, 2 | `#gardenPot2` "Daisy, Leaves" | All watered |
| No Pillie Plus | `pillie://debug/garden?plus=off` | Seeds, 2 | `#gardenPot2` "Daisy, Leaves" | All watered |
| The real garden | `pillie://debug/garden?switch=on` | The saved garden's | The saved garden's | Follows the log |
| A new real garden | `pillie://debug/garden?switch=on&reset=1` | Seeds, 5, or 6 if today is logged | Every one "Empty pot", five unless the current streak opens more shelves | Follows today |

A frozen garden reads "All watered" because no plant can take water. Hiding does not yet
remove the tab or the Home card: that screen is a later ticket. `GardenTests` builds every
state above from the same parser, so the table's values are proved on Linux.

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
20. You have 13.", a grey "7 more seeds"), or the plant ("Goes in as a bulb. Grown after 4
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

## Not reachable on a simulator

- Haptics.
- How the plants feel under a finger. A swipe across a plant proves it bends; judge the
  feel on a phone in a Release build.

## Flows

- `garden.flow`: the tab on day 9 with a full can, a tap on the can growing every plant,
  a garden two days missed, and German.
- `garden-wall.flow`: the wall beside board section 5. An empty first shelf with the next
  shelf outlined (`days=0`), a half-planted wall of four shelves with the lock chip pinned
  (`shelves=4&planted=10`), and a full wall of thirty with its shelf pins, scrolled up
  (`full=1`).
- `plant-gallery.flow`: daisy and tomato at every stage and condition, a finger dragged
  across a grown daisy, a leaf cut with the shears, and water growing it back. Then the sheet
  of every drawn plant in six states, and sunflower, rose, bluebell, strawberry and pea at
  every stage and condition.
- `garden-switch.flow`: the switch off (three tabs), on (four tabs, Garden third, the Garden
  tab open), Settings and History from the four-tab bar, and off again.
- `garden-follows-log.flow`: the real garden with the Garden pane closed. A pill logged on
  Home, undone and logged again reads the same seeds; a missed day corrected in History pays
  its seed; a pill logged from the notification fills the can.
- `garden-covered-day.flow`: a can covering Nov 10 on the History board (ENG-281). The line
  shows on the 10th and not on the uncovered 4th, and Home's streak reads 11.
- `garden-states.flow`: every link in the table above opens the state it names.
- `garden-plant.flow`: the seed menu on each tab, a daffodil carried (rings) and planted for 10
  of 13 seeds, then not enough seeds, no seeds, every pot full, a packet dropped on a taken pot
  and cancelled, and the menu in German and in Arabic.
