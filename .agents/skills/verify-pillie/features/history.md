# History

History is the calendar tab (A2 redesign, ENG-260). Under the title it shows
stat chips, then one white card that holds the month and, under it, a day
card. Tapping a day shows it in the day card; a past day the user can still
correct gets taken / missed / break buttons there (ENG-268).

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
  streak for the current and past months ("Pill 17 taken at 8:02 AM" once
  checked in; the time is `PillDay.takenAt`, stored from ENG-268 on), "Before
  your first pack" for a month before the first pack, and the next break for a
  month ahead. Id `historyDaySlot` (the date and title lines).
- `history-day-card` (ENG-268): tapping a day selects it (ink ring, cream gap;
  a missed day fills amber) and the day card shows that day. Tapping it again,
  or today, or paging the month goes back to today. Days before pill 1 are not
  tappable (ENG-256). The title comes from `Services/HistoryDayFacts.swift`,
  resolved by `HistoryMonthSource.dayContent(for:)`.
- `history-discovery-banner` is a one-shot "Days are tappable now" banner
  shown until dismissed. `Views/Calendar/HistoryDiscoveryBanner.swift`,
  `Services/HistoryDiscoveryAnnouncement.swift`.
- `history-day-correction`: a selected past day that `DayCorrectionPolicy`
  allows editing shows one icon button per allowed outcome, ids
  `historyDayAction.taken`, `historyDayAction.unlogged`,
  `historyDayAction.breakDay`; the day's current state wears the ink ring.
  A tap runs `store.correctPastDay`, as the old sheet did. History no longer
  opens `HistoryDayCorrectionSheet`; Home's pack card still does until
  ENG-265. `HistoryDaySlot.swift`, `Models/DayCorrection.swift`.

## How to get to it (user POV)

- Tap the History tab.
- Swipe the month left/right, or tap a chevron next to the month name.
- Tap a day: the card under the month shows it. On a past day, tap taken,
  missed or break to say what really happened.

## Driving it with flows

- `flows/history-calendar.flow` pins the clock, opens History, and swipes to
  the previous month and back. Proof is the month header text.
- `flows/history-correction.flow` seeds `developerScenario.missedRecentDays`,
  selects `historyEditableDay.<monthID>.<day>`, taps `historyDayAction.taken`,
  and proves the day's accessibility label changed from "...: Missed" to
  "...: Done".
- `flows/history-day-card.flow` walks the day card on the board month: today,
  a done day, a missed day corrected to taken and back, a day ahead, a coming
  break, deselecting, a month before the start (no tappable days), today's
  check-in time, a pill from before Pillie (`midpack`) and a passed break plus
  a missed day corrected to break (`afterbreak`).
- `flows/history-day-card-rtl.flow` does the same selection and correction in
  Arabic (right to left).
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
  `DayCorrectionPolicy.options` allows editing. Other tappable days are
  `historyDay.<monthID>.<day>`; days before pill 1 have no id.
- The flows pin `/fixed-now` to a 15:00 UTC instant and assume the simulator's
  local day matches it.
- The month drag only recognizes a horizontal pan that starts inside the week
  rows; a swipe elsewhere scrolls the page.
- `/history-state` replaces every pack; run it after `/fixed-now`, since the
  seed counts days back from the pinned clock.
