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
bought for 10 seeds covers a missed day. A hidden or locked garden is frozen: days still
pay seeds and nothing grows, dries or dies. `GardenDayWalk.swift` turns the streak walk into
garden days. `GardenScene` runs the plants: each is a `PlantRig` (`Views/Garden/Plant/`), a
tree of jointed chains with springs, drawn from the vector parts in
`Resources/GardenParts.bin` (packed from the prototype's parts by
`Pillie/scripts/garden-rig/pack-parts.py`). `Pillie/scripts/garden-rig/run.sh` proves the rig
against the prototype's engine on Linux, with no simulator.

The rules have Linux tests: `Pillie/scripts/garden-rules/run.sh` runs
`PillieTests/GardenTests.swift`, one test per rule in the garden's edge-case table, with
only a Swift toolchain. Run it after any change to the rule files.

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

`pillie://debug/garden?days=N&missed=M&water=poured` (`PillieApp.swift`, samples in
`GardenDebugSamples.swift`) opens the Garden tab on a garden grown by the real rules:
`days` on track with everything planted and watered as seeds allow, then `missed` days
missed. Four or more missed days show a dead wall. With no missed days the can is full
unless `water=poured`. The sample stops
following the streak until the app relaunches. Open `/plus-home` first.

## Plant gallery

`pillie://debug/plants?plant=tomato&stage=4&dry=2` (`Views/Developer/GardenPlantGalleryView.swift`,
also the "Plant gallery" row of the developer menu, `#developerPlantGalleryRow`) shows one
plant on a pot at any stage (0 to 4) and condition (`dry` 0 to 4, 4 is dead), with the garden
switch on or off. The pot is `#plantGalleryPot`. Its label is the plant, stage and condition
("tomato, Grown, Wilting") and its value is "Resting" once nothing has moved for a moment,
"Moving" otherwise. A drag on it is a finger, or a blade after a tap on "Shears".
`#plantGalleryWater` rains on it, and enough water grows back what was cut. Under it,
`#plantGalleryStates` is one row of the board "Every plant, every state".

## Not reachable on a simulator

- Haptics.
- How the plants feel under a finger. A swipe across a plant proves it bends; judge the
  feel on a phone in a Release build.

## Flows

- `garden.flow`: the tab on day 9 with a full can, a tap on the can growing every plant,
  a packet dragged onto an empty pot, a garden two days missed, and German.
- `plant-gallery.flow`: daisy and tomato at every stage and condition, a finger dragged
  across a grown daisy, a leaf cut with the shears, and water growing it back.
- `garden-switch.flow`: the switch off (three tabs), on (four tabs, Garden third, the Garden
  tab open), Settings and History from the four-tab bar, and off again.
