# History

History is the calendar tab (A2 redesign, ENG-260). Under the title it shows
stat chips, then one white card that holds the month and, under it, a day
slot. A past due day the user can still correct opens a bottom sheet to
rewrite that day's status.

## Sub-features

- `history-open` selects the History tab and shows its title, with the streak
  chip beside it from a streak of 1. `Views/Calendar/HistoryView.swift`.
- `history-chips` shows done and missed counts for the displayed month and
  "in N days" to the next break. Each chip hides at zero (ENG-256).
  `HistoryStatChips` in `Views/Calendar/HistoryDaySlot.swift`, ids
  `historyChip.done`, `historyChip.missed`, `historyChip.break`.
- `history-grid` draws the displayed month as week rows, as tall as the month
  has weeks (4 to 6). Done days fuse into one green capsule per week row,
  pills backfilled before Pillie are pale green, a missed day is a dashed
  amber circle, today has a ring, a passed break is filled lavender and a
  coming one is a dashed outline. The week starts on the locale's first
  weekday. Values come from `Services/HistoryMonthModel.swift` (pure, built by
  `Views/Calendar/HistoryMonthSource.swift`); drawing is
  `Views/Calendar/HistoryMonthPage.swift`.
- `history-pager` swipes (or steps via `historyMonthPrevious` /
  `historyMonthNext`) one month at a time. The strip is UIKit-driven
  (`Views/Calendar/HistoryMonthPager.swift`) and every page is laid out at six
  weeks; the card clips to the displayed month's height.
- `history-day-slot` sits under the month and its grabber: today's pill and
  streak for the current and past months, "Before your first pack" for a month
  before the first pack, and the next break for a month ahead. Id
  `historyDaySlot`. The selected day card replaces it in ENG-268.
- `history-discovery-banner` is a one-shot "Days are tappable now" banner
  shown until dismissed. `Views/Calendar/HistoryDiscoveryBanner.swift`,
  `Services/HistoryDiscoveryAnnouncement.swift`.
- `history-day-correction`: tapping a past day that `DayCorrectionPolicy`
  allows editing opens a sheet to rewrite it to Taken / Missed / Break.
  `HistoryWeekRowView` in `Views/Calendar/HistoryMonthPage.swift`,
  `Views/Calendar/HistoryDayCorrectionSheet.swift`, `Models/DayCorrection.swift`.

## How to get to it (user POV)

- Tap the History tab.
- Swipe the month left/right, or tap a chevron next to the month name.
- Tap a past day: a sheet opens to say what really happened that day.

## Driving it with flows

- `flows/history-calendar.flow` pins the clock, opens History, and swipes to
  the previous month and back. Proof is the month header text.
- `flows/history-correction.flow` seeds `developerScenario.missedRecentDays`,
  opens the correction sheet for `historyEditableDay.<monthID>.<day>`, picks
  `historyDayCorrection.taken`, and proves the day's accessibility label
  changed from "...: Missed" to "...: Done".
- `flows/history-states.flow` shoots every calendar state from the boards,
  seeded with `pillie://debug/history-state?state=board|midpack|afterbreak|dayone`
  and pinned with `/fixed-now`: November 2026 with runs, misses and the coming
  break; December (month ahead); October and August (before the first pack,
  August is six weeks tall); pills taken before Pillie; day one; the first
  day after a passed break.
- `flows/history-states-locale.flow` shoots the board month in German (Monday
  week start) and Arabic (right to left).
- `monthID` is `MonthCursor.identity(for:)`, `"\(year)-\(month)"` with no
  zero-padding, e.g. `2026-9`.

## Gotchas

- The tab label, month header and chips are localized. Match the dump for
  the active language when `lang` isn't `en`.
- `historyEditableDay.<monthID>.<day>` only exists for a day
  `DayCorrectionPolicy.options` allows editing. Don't assume every visible
  day is tappable.
- The flows pin `/fixed-now` to a 15:00 UTC instant and assume the simulator's
  local day matches it.
- The month drag only recognizes a horizontal pan that starts inside the week
  rows; a swipe elsewhere scrolls the page.
- `/history-state` replaces every pack; run it after `/fixed-now`, since the
  seed counts days back from the pinned clock.
