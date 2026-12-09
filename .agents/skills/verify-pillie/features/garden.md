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
`Resources/GardenParts.json`.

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

Add `cans=N&back=B` to also buy `N` cans on the first day back from the missed run, then
settle `B - 1` more on-track days before today: the lead-in holds back enough seeds to
afford them. The real streak elsewhere in the app (Home, History) bridges past whichever
calendar day the can covers, because `PillieTabBar`'s `MainTabs` mirrors the sample's
`coveredDays` into `PillStore.canCoveredDays` the same way it would from a bought-in-app
can (ENG-281). Pick `missed`, `cans` and `back` so the covered day lands on a day the real
pill log also missed, to see the bridge on a real pack (see `garden-covered-day.flow`).

## A watering can keeps the streak (ENG-281)

A run of one or two missed days, every one covered by a bought can, neither adds to the
streak nor ends it (`StreakWalk.bridged(_:covered:)`); three or more never bridge, however
many are covered. The covered day still reads as missed everywhere but the streak: the
pill log, `scheduleSnapshot`, reminders, pack position and blocking never change, and the
garden itself still dries and counts the day as missed (`GardenDayWalk.swift`). History's
day card for a covered missed day adds a sage line, "A watering can covered this day."
(`history.day.can_covered`), under the same correction buttons any missed day gets.

## Not reachable on a simulator

- Haptics.
- How the plants feel under a finger. A swipe across a plant proves it bends; judge the
  feel on a phone in a Release build.

## Flows

- `garden.flow`: the tab on day 9 with a full can, a tap on the can growing every plant,
  a packet dragged onto an empty pot, a garden two days missed, and German.
- `garden-switch.flow`: the switch off (three tabs), on (four tabs, Garden third, the Garden
  tab open), Settings and History from the four-tab bar, and off again.
- `garden-covered-day.flow`: a can covering Nov 10 on the real board (ENG-281), History's
  covered-day line on the 10th and its absence on the still-uncovered 4th, and Home's
  streak bridging past it.
