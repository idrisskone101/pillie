# paywall_concept_v1 proof

iPhone 17 Pro simulator (402 x 874 pt), app build `fded4af7`, US prices from
`pillie://debug/paywall-prices?store=us`. Delete this folder before the merge.

## Buy button gap, English

Points from the bottom of the buy button to the bottom of the screen. A negative
number would mean the button is cut off.

| Arm | Wall, streak + plants | Wall, streak | Wall, no check-ins | During trial |
| --- | --- | --- | --- | --- |
| control | 61 | 104 | 145 | 135 |
| reviews | 10 | 27 | 143 | 23 |
| garden | 50 | 104 (control) | 145 (control) | 135 (control) |
| price_by_day | 57 | 100 | 145 | 131 |
| lifetime | 9 | 52 | 145 | 83 |

All 20 fit. In `reviews` and `lifetime` on the fullest wall the button ends
inside the home indicator's area. The no-check-ins board has spare height, so an
extra row there does not move the button.

## Buy button gap, longer languages (wall, streak + plants)

| Arm | German | French | Spanish |
| --- | --- | --- | --- |
| control | 27 | 11 | 11 |
| reviews | **-42** | **-40** | **-40** |
| garden | 16 | 1 | 1 |
| price_by_day | 23 | 23 | 23 |
| lifetime | **-40** | **-56** | **-56** |

The button is cut off in `reviews` and `lifetime` in these three languages; in
Spanish and French `lifetime` it is off the screen until she scrolls. Other
languages were not measured.

## Departures from the brief

- The badge says "9¢ a day", not "8¢": $29.99 / 365 is 8.2¢, rounded up.
- `reviews` drops the handwritten line on every trial-ended wall. The quotes need
  three lines at 15 pt, so the cards are three lines tall, not two. During the
  trial nothing is dropped.
- VoiceOver reads "5-star review on the App Store, quote", the existing key.
- `lifetime` trims the plan rows from 70 to 62 pt and the space between them from
  10 to 8 pt, or the button leaves the screen.
- `garden` shows control, still exposed, during the trial, without a living plant
  and with the garden off. `lifetime` does the same without a lifetime package.
  Those installs dilute the result.
- The garden card draws her healthiest plants first, then the furthest grown.

## Control

The control wall and during-trial shots match the earlier control shots on this
branch, scaled to 1x, except for the prices (test store then, US prices now).
