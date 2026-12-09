# Garden

The Garden tab (`Views/Garden/`): shelves of pots, a watering can and seed packets.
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

## What a flow can reach

- The tab: `#tabBarGarden`. The header chip is `#gardenSeedChip`, the status row
  `#gardenStatus`.
- Pots are `#gardenPot0` upward, the first shelf (the lowest) first, five to a shelf.
  A pot's label is its plant, stage and condition ("Daisy, Bud, Thirsty"), or "Empty pot".
- The can is `#gardenCan`. A tap waters every plant at once. Its value is the status.
- Packets are `#gardenPacket.daisy` and `#gardenPacket.tomato`. Planting is a drag from a
  packet to an empty pot: `swipe` from the packet's centre to the pot's centre, slowly.
- The next shelf's early-open button is `#gardenOpenShelfButton`, shown only when the
  seeds cover its price.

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
- Then `seeds=S` sets the seeds, `shelves=K` opens shelves (1 to 6), `full=1` opens six
  shelves and plants all thirty pots (daisy and tomato in turn, every stage in turn),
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
| A full wall of thirty | `pillie://debug/garden?full=1` | Seeds, 2 | `#gardenPot0` "Daisy, Seed", `#gardenPot1` "Tomato, Sprout", `#gardenPot4` "Daisy, In bloom", `#gardenPot29` "Tomato, Ripe" | Can is full |
| Waters itself | `pillie://debug/garden?itself=1` | Seeds, 2 | `#gardenPot2` "Daisy, Bud" | All watered |
| Hidden | `pillie://debug/garden?hidden=1` | Seeds, 2 | `#gardenPot2` "Daisy, Leaves" | All watered |
| No Pillie Plus | `pillie://debug/garden?plus=off` | Seeds, 2 | `#gardenPot2` "Daisy, Leaves" | All watered |
| The real garden | `pillie://debug/garden?switch=on` | The saved garden's | The saved garden's | Follows the log |
| A new real garden | `pillie://debug/garden?switch=on&reset=1` | Seeds, 5, or 6 if today is logged | Every one "Empty pot", five unless the current streak opens more shelves | Follows today |

A frozen garden reads "All watered" because no plant can take water. Hiding does not yet
remove the tab or the Home card: that screen is a later ticket. `GardenTests` builds every
state above from the same parser, so the table's values are proved on Linux.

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

`pillie://debug/plants?sheet=1&stage=4&dry=0` shows all of them on one screen in that one
state, five across, each labelled with its plant ("chives"). It is the sheet to hold against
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

- `garden.flow`: the tab on day 9 with a full can, a tap on the can growing every plant,
  a packet dragged onto an empty pot, a garden two days missed, and German.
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
