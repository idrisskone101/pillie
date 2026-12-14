# Garden edge case walk (ENG-303)

All 56 rows of `.agents/skills/verify-pillie/references/garden-edge-cases.md`, walked on the iPhone 17 Pro simulator (iOS 27) on Dec 9 2026 with a Debug build of this branch and the garden on.

How to read it:

- **Flow** means a scripted run under `.agents/skills/verify-pillie/flows/`. A flow only passes when each `wait` and `expect` on labels and ids holds, so a pass is a check of the words on screen as well as a picture.
- **Test** means a unit test by its name in `Pillie/PillieTests/Garden*Tests.swift`. Rule-only rows have no screen and cite a test.
- Screenshots are in `docs/qa/garden-edge-case-walk/`, named by row number.
- **Pass** means the app did what the row says. **Not built** and **Not driven** rows say why.

Two things to know before reading the rows:

1. The seed row on the pill taken screen is in the accessibility outline with the right words in every case, but most screenshots (rows 6, 7 and 36) were taken as the label appeared, before the row had faded in, so the picture does not show it. Row 21b does show it. The words are checked by the flow; the look of the row is not proven by these pictures.
2. `garden-shears.flow` fails its first step (the drag cut up close), on this branch and on redesign before it. See row 40.

## Starting out

| # | Case | Result | How it was proven | Screenshot | Board |
|---|---|---|---|---|---|
| 1 | First visit, nothing planted | Pass | Flow `garden-first`: one shelf, five "Empty pot", "Seeds, 5", hint "You have 5 seeds, A daisy costs 5. Tap Seeds." A fresh install in Release, walked through onboarding, opens on the same shelf with 6 seeds and a full can, because onboarding logs today's pill and that pays one seed (`docs/qa/garden-on-release/02-release-garden-first-visit.jpg`). | `01-01-first-visit.jpg` | 13 |
| 2 | A full can and nothing planted | Pass | Flow `garden-first`: "Nothing to water, Plant a seed first", can reads Full. Pill screen: outline label "1 seed earned, You have 6. A daisy costs 5." in `garden-pill-row` (shot too early to show it, see note 1). | `02-05-full-can-empty-pots.jpg`, `02b-06-nothing-planted.jpg` | 13 |
| 3 | Updating with a streak already running | Pass | Flow `garden-first` with an 86-day streak: 25 pots, "5 shelves open, Your 86 days count", "Seeds, 5". | `03-04-head-start.jpg` | 13 |
| 4 | Patch or ring instead of the pill | Pass | Flow `garden-first`: "Can is full, Patch on, day 3 of 7" and "Ring in, day 10 of 21" with nothing logged, on a sample and on a real patch schedule. The four missed changes rule: test "Patch and ring: a missed change is one missed day, and the days after it rest". | `04-07-patch-day.jpg`, `04b-08-ring-day.jpg`, `04c-10-real-patch-day.jpg` | 13 |
| 5 | First visit during a break week | Pass | Flow `garden-first`: "Resting, Seeds planted today wait for water", can reads Resting. | `05-06-first-visit-on-a-break.jpg` | 10 |

## An ordinary day

| # | Case | Result | How it was proven | Screenshot | Board |
|---|---|---|---|---|---|
| 6 | Pill taken | Pass, with note 1 | Flow `garden-follows-log`: after the real Take pill the seed chip goes up by one and the can reads Full. Pill screen label "1 seed earned, The watering can is full" is in the outline; the shot is too early to show it. | `06-02-pill-logged.jpg`, `06b-01-ordinary-day.jpg` | 1 |
| 7 | Every seventh day in a row | Pass, with note 1 | Flow `garden-pill-row`: label "4 seeds earned, A week in a row. The can is full." in the outline; the shot is too early to show it. Test "Every seventh day: four seeds, a week in a row". | `07-02-seventh-day.jpg` | 2 |
| 8 | Water never poured, or half poured | Pass | New flow `garden-soak`: a daisy planted, check-in done, can left full. The next day the pot reads "Daisy, Sprout" and the can is empty again. | `08-01-can-full-not-poured.jpg`, `08b-02-soaked-in-overnight.jpg` | 3 |
| 9 | Pill logged from the notification | Pass | Rule only. Tests "Pill logged from the notification" and "Pill logged from the notification while the app was closed". The flow `garden-follows-log` also logs through the notification path and finds the can full. | `09-07-logged-from-the-notification.jpg` | rule only |
| 10 | Empty can dragged anyway | Pass | Flow `garden-water`: the can is dragged with no water, nothing pours, hint "Can is empty, Today's check-in fills it". | `10-09-empty-can-dragged.jpg` | 15 |
| 11 | Water on a watered plant, an empty pot or a dead plant | Pass | Rule only. Test "Water on a watered plant, an empty pot or a dead plant". | none | rule only |
| 12 | Pill undone on Home | Pass | Flow `garden-follows-log`: Undo takes the seed and the water back ("Can is empty"), taking it again restores both, and the seed count is the same as after the first take. | `12-03-pill-undone.jpg`, `12b-04-pill-logged-again.jpg` | 17 |
| 13 | A past day fixed in History, or caught up late | Pass | Flow `garden-follows-log`: a missed day shows "1 missed day" with a can for sale; after the day is corrected in History the garden has no missed day. | `13-05-a-day-missed.jpg`, `13b-06-missed-day-corrected.jpg` | 17 |
| 14 | A day marked as skipped | Not driven on the simulator | A pill dose cannot be marked as a break in History, so there is no path to tap for the pill. Test "A day marked as skipped" and "A skipped day with nothing to take: nothing dries today". The resting look is the break week shot. | `14-08-break-week.jpg` | 10 |

## Missed days

| # | Case | Result | How it was proven | Screenshot | Board |
|---|---|---|---|---|---|
| 15 | One missed day | Pass | Flows `garden-missed` and `garden-can`: "Thirsty, 1 missed day", empty can, "Buy a can 10", and the sheet "Buy for 10". | `15-01-one-missed-day.jpg`, `15b-02-sheet-one-day.jpg` | 10 |
| 16 | Two missed days | Pass | Flow `garden-missed`: "Wilting, 2 missed days". The two-can choice is proven by test only: "Two missed days: two cans for 20 keep the streak, or one can for 10". The debug sample gardens begin after their streak, so their sheet says the streak has already ended and there is no screenshot of the two-can sheet. | `16-02-two-missed-days.jpg`, `16b-06-sheet-two-days-streak-ended.jpg` | 15 |
| 17 | Three missed days | Pass | Flow `garden-missed`: "Dried out, One more and they die", "Buy a can 10" still offered. Sheet says the streak has ended. Test "Three missed days: the streak has ended, and a can is the plants' last day". | `17-03-three-missed-days.jpg`, `17d-three-missed-wall.jpg`, `17c-three-missed-sheet.jpg` | 15 |
| 18 | Four missed days | Pass | Flow `garden-missed`: every planted pot reads "Dead", hint "Water no longer helps, Cut them at the soil and replant". | `18-05-dead-wall.jpg` | 11 |
| 19 | Seeds and bulbs still underground | Pass | Test "Seeds and bulbs still underground". No sample garden holds an unsprouted seed on a dead wall, so there is no screenshot. | none | 11 |
| 20 | Not enough seeds for a can | Pass | Flow `garden-can`: "Not enough seeds", "A can costs 10 seeds and you have 6. Today's check-in fills the can for free and brings a seed.", button "4 more seeds" disabled. | `20-07-sheet-short.jpg` | 15 |
| 21 | Pill taken first, after missed days | Pass | Flow `garden-states`: "Can is full, 2 missed days" with "Buy a can 10" still there on the first day back. Pill screen row "1 seed earned, A can for the days you missed is on sale today" (painted in this shot). Test "Pill taken first after missed days: Buy a can replaces Water all". The offer ending after that day: test "A day back after missed days, with no can bought". | `21-06-first-day-back.jpg`, `21b-04-after-missed-days.jpg` | 15 |
| 22 | No missed day | Pass | Flow `garden`: a nine day garden has no `gardenBuyCan`. Test "No missed day: nothing to buy". | `22-01-day-nine-can-full.jpg` | 15 |
| 23 | A break week in the middle of missed days | Pass | Flow `garden-missed`: "Resting, Break day 2 of 7. Nothing dries." with the can still for sale. Test "A break inside missed days keeps the plants as they were". | `23-09-break-after-missed-days.jpg` | 18 |
| 24 | Coming back after a long time | Pass | Flow `garden-missed`: the dead wall opens with "The garden dried out" once, and a second visit does not show it again. | `17b-04-dried-out-note.jpg`, `24-06-not-shown-again.jpg` | 17 |
| 25 | Waters itself, then a missed day | Pass | Extra run (`pillie://debug/garden?days=12&missed=2&itself=1&seeds=13`): no can in the tray, the plants are dry and "Buy a can" sits in the hint row. Test "Watering itself: missed days read the same, with no can and the pill watering it". | `25-waters-itself-missed.jpg` | 15 |

## Seeds

| # | Case | Result | How it was proven | Screenshot | Board |
|---|---|---|---|---|---|
| 26 | Not enough seeds for a plant | Pass | Flow `garden-plant`: the faded Sunflower tile is tapped, footer "Costs 20. You have 13.", button "7 more seeds". | `26-07-not-enough-seeds.jpg` | 14 |
| 27 | No seeds at all | Pass | Flow `garden-plant`: the menu opens with "No seeds yet. Each check-in brings one. Every seventh day in a row brings four." | `27-08-no-seeds.jpg` | 14 |
| 28 | Every pot full | Pass | Flow `garden-plant`: "Every pot is full", button "No empty pot", seed count unchanged. Test "Every pot full: nothing is spent". | `28-09-every-pot-full.jpg` | 14 |
| 29 | Packet dropped on a taken pot, or off the shelf | Pass | Flow `garden-plant`: "This pot is taken", the packet is back in the tray, "Seeds, 13" unchanged. | `29-10-dropped-on-taken-pot.jpg` | 14 |
| 30 | Changing your mind while carrying a packet | Pass | Flow `garden-plant`: Cancel beside the hint puts the tray back, seeds unchanged. | `30-11-cancelled.jpg` (after Cancel), `29-10-dropped-on-taken-pot.jpg` (Cancel showing) | 8 |
| 31 | Planting while the garden is wilting or resting | Pass | Rule only. Tests "Planting while the garden is wilting: the seed waits and does not dry" and "Planting while the garden is resting: allowed". | none | rule only |
| 32 | 72 kinds in one menu | Pass | Flow `garden-plant`: tabs Flowers 36, Food 24, Herbs 12, each scrolls. | `32-01-menu-flowers.jpg`, `32b-02-menu-food.jpg`, `32c-03-menu-herbs.jpg` | 8 |
| 33 | Long plant names in other languages | Pass | Flow `garden-plant` in German and Arabic: "Gänseblümchen", "Hasenglöckchen" and "Studentenblume" break onto a second line and their rows are taller. | `33-12-menu-german.jpg`, `33b-13-menu-arabic.jpg` | 14 |

## Shelves

| # | Case | Result | How it was proven | Screenshot | Board |
|---|---|---|---|---|---|
| 34 | Locked shelf tapped | Pass | Flow `garden-shelves`: "Open shelf 2 now? It opens by itself in 7 days, at 7 days in a row. Or open it today for 15 seeds." | `34-01-shelf-sheet.jpg` | 16 |
| 35 | Not enough seeds for the shelf | Pass | Flow `garden-shelves`: "Opening it today costs 15 seeds and you have 3.", button "12 more seeds". | `35-03-shelf-sheet-short.jpg` | 16 |
| 36 | Shelf opened by the streak | Pass, with note 1 | Flow `garden-pill-row`: label "4 seeds earned, A new shelf is open" in the outline; the shot is too early to show it. Flow `garden-shelves`: the new shelf carries the "New shelf" mark once. | `36-03-shelf-opened.jpg`, `36b-04-new-shelf.jpg` | 16 |
| 37 | Streak ends | Pass | Tests "Streak ends" and "Streak ends: the shelves stay, the next needs a new streak or seeds". Extra run (`pillie://debug/garden?days=16&missed=4`): on the dead wall the three shelves the streak opened are still open, and the next reads "Opens at 30 days in a row, or 40 seeds". | `37-streak-ended-shelves-open.jpg` | 16 |
| 38 | The sixth shelf | Pass | Flow `garden-shelves`: "Opens at 100 days in a row, or 85 seeds". Test "The sixth shelf". | `38-06-sixth-shelf.jpg` | 16 |
| 39 | All six shelves full | Pass | Flows `garden-wall` and `garden-plant`: thirty pots, and the menu says "Thirty pots is the whole wall. Clear a pot to plant something new." | `39-03-full-wall.jpg`, `28-09-every-pot-full.jpg` | 14 |

## Plants

| # | Case | Result | How it was proven | Screenshot | Board |
|---|---|---|---|---|---|
| 40 | Leaf or stem cut | Pass by pot action, drag not proven | Flow `garden-access`: Trim from the pot action cuts the plant ("It grows back with the next watering"). The finger drag in `garden-shears.flow` did not cut in three runs (the wait for "Cut. It grows back with the next watering." timed out), and it fails the same way on redesign before this work (204c13fd), so the flow is out of date, most likely since the shears change in #482. The drag itself is not proven here. Sweep rules: the tests in `GardenShearsTests`. | `40-05-trimmed.jpg` | 7 |
| 41 | Bloom or fruit picked | Not built | Picking and the vase are ENG-296, which is not in the app. | none | 17 |
| 42 | Living plant removed | Pass | Flow `garden-access`: "Remove this plant? It is cut at the soil and the pot is free. The seeds it cost do not come back.", then "Pot cleared" with the seed count unchanged. | `42-06-remove-asks.jpg`, `42b-07-pot-cleared.jpg` | 17 |
| 43 | Dead plant | Pass | Flow `garden-missed`: "Clear the pots" empties the dead pots with no question and no seeds back. Test "A dead plant can only be removed". The shears sweep on a dead plant is later in `garden-shears.flow` and was not reached. | `43-07-pots-cleared.jpg` | 11 |
| 44 | A grown plant | Pass | Rule only. Test "A grown plant". | none | rule only |
| 45 | Tall plants | Pass | Flow `garden-wall`: on the full wall the tallest plants reach the front edge of the shelf above and go no higher. | `45-04-full-wall-scrolled-up.jpg` | 5 |

## Settings, time away and access

| # | Case | Result | How it was proven | Screenshot | Board |
|---|---|---|---|---|---|
| 46 | Waters itself | Pass | Flows `garden-water` and `settings-garden`: "Watered with your check-in", the tray has only Shears and Seeds. The Settings line reads "A check-in waters the garden for you." | `46-10-waters-itself.jpg`, `46b-03-waters-itself-no-can.jpg` | 4 |
| 47 | Garden hidden | Pass | Flow `settings-garden`: three tabs, no card on Home, no row on the pill screen. Frozen: test "A frozen garden, hidden or without Plus, has no row" and "Hidden is off even with Plus". | `47-06-hidden-three-tabs.jpg`, `47b-07-hidden-no-card.jpg` | 4 |
| 48 | Garden turned back on | Pass | Flow `settings-garden`: four tabs and the card are back, with the seeds earned while it was hidden. | `48-09-shown-four-tabs.jpg`, `48b-10-shown-card-back.jpg` | 18 |
| 49 | No Pillie Plus | Pass | Flow `garden-locked`: the Garden tab stays, the wall is grey with "Your garden is paused until you have Pillie Plus." and "Get Pillie Plus", Home has no garden card, and it opens again as it was when Plus is back. | `49-01-locked-wall.jpg`, `49b-02-plus-sheet.jpg`, `49c-03-home-no-garden.jpg` | not drawn |
| 50 | VoiceOver | Pass | Flow `garden-access`: each pot is one element; plant, water, trim and remove all run from pot actions with no drag, and "Water all" is a button. | `50-02-planted-with-no-drag.jpg`, `50b-03-one-pot-watered.jpg` | 18 |
| 51 | Reduce Motion | Pass | Flows `garden-access` and `garden-closer` with Reduce Motion on: watering and stepping closer end in the same states. Still frames cannot show the fade itself, so the motion needs a look on a phone. | `51-12-reduce-motion-watered.jpg`, `51b-07-reduce-motion-closer.jpg` | 7 |
| 52 | Larger text | Pass | Flow `garden-large-text` at the largest accessibility size: hint and buttons wrap, tray labels stay readable, sheets scroll. | `52-01-wall.jpg`, `52b-03-carrying.jpg`, `52c-08-can-sheet.jpg` | not drawn yet |
| 53 | New phone or reinstall | Pass | Rule only. Test "New phone or reinstall". A fresh install in Release started at one shelf, five empty pots and 6 seeds (5, plus one for the pill logged in onboarding). | none | rule only |
| 54 | Clock changes and travel | Pass | Rule only. Tests "Clock changes and travel" and "Clock changes and travel: set back a day, then forward again". | none | rule only |
| 55 | Dark mode | Pass | Rule only. The app is light only; nothing to drive. | none | rule only |
| 56 | Notifications | Pass | Rule only. The garden schedules none: no garden code calls the notification scheduler (checked by search, see the report). | none | rule only |

## Release build on the simulator

A Release build of this branch, fresh install, walked through onboarding by taps (Release has no debug links). Screenshots in `docs/qa/garden-on-release/`.

| Check | Result | Screenshot |
|---|---|---|
| Four tabs: Today, History, Garden, Settings | Pass | `01-release-home-on-trial.jpg`, `03-release-history.jpg`, `04-release-settings.jpg` |
| Fresh install on trial: one shelf, five empty pots | Pass. Seeds read 6, not 5: the pill logged in onboarding pays one, and the can is full for the same reason. | `02-release-garden-first-visit.jpg` |
| Plus state, trial | Reached in Release ("14 days left", garden open). | `05-release-trial-sheet.jpg` |
| Plus state, paid | Debug only (`pillie://debug/plus-home`); every garden flow runs in it. A Release simulator build cannot finish a purchase. Test "An entitlement alone opens the garden". | walk rows above |
| Plus state, no Plus | Debug only (`garden?plus=off` and `trial-clear`, flow `garden-locked`). Release would need the trial to run out. Test "Neither an entitlement nor an active trial locks the garden". | `../garden-edge-case-walk/49-01-locked-wall.jpg` |
| Paywall lists Garden under "Included in Plus" | Release showed the classic paywall with real prices and Garden in the list. Which paywall shows is set by the `paywall-design` flag, so the S3 one was checked in Debug, and it lists Garden too. | `06-release-paywall.jpg`, `debug-paywall-s3.jpg`, `debug-paywall-classic.jpg` |
| Purchase success lists Garden | Debug only (flow `paywall-success`): "Back on now" lists Garden. | `debug-purchase-success.jpg` |
