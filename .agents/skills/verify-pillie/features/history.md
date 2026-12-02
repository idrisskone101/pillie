# History

History is the calendar tab (A2 redesign, ENG-260). Under the title it shows
stat chips, then one white card that holds the month and, under it, a day
card. Tapping a day shows it in the day card; a past day the user can still
correct gets taken / missed / break buttons there (ENG-268). Pulling the white
card up, or tapping its grabber, folds the month to one week and lists the
past days under the day card (ENG-269).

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
- `history-fold` (ENG-269): a pull up on the white card, or a tap on the
  grabber (`historyFoldGrabber`, label "Show this week" / "Show the month"),
  folds the month to the selected day's week, or this week when nothing is
  selected. A pull down from the top of the page, or another tap, opens it.
  One progress value drives it (`Views/Calendar/HistoryFold.swift`, numbers in
  `Services/HistoryFoldGeometry.swift`): the finger sets it, a spring settles
  it, and layout changes only when the settle lands. With Reduce Motion
  nothing tracks: a 24 pt pull or a tap cross-fades. Folded, the other weeks
  are hidden from VoiceOver and taps. Paging the month keeps the fold; a month
  without today rests on the week nearest today.
- `history-day-list` (ENG-269): under the folded week's day card, the past
  days newest first, from yesterday back to the first pack, 30 at a time.
  Rows read "Taken 8:04 AM" (the time only for doses checked in on their day),
  "Taken", "Missed" or "Break"; patch and ring days with no task are left out.
  A row is a button, id `historyListDay.<monthID>.<day>`, label the day
  ("Monday 16"), value the status. Tapping it selects that day as the month
  does, and the week row moves to its week. A first day has no list.
  `Views/Calendar/HistoryDayList.swift`, rows from
  `HistoryMonthSource.dayList(from:limit:)`.
- `history-discovery-banner` is a one-shot "Days are tappable now" banner
  shown until dismissed. `Views/Calendar/HistoryDiscoveryBanner.swift`,
  `Services/HistoryDiscoveryAnnouncement.swift`.
- `history-day-correction`: a selected past day that `DayCorrectionPolicy`
  allows editing shows one icon button per allowed outcome, ids
  `historyDayAction.taken`, `historyDayAction.unlogged`,
  `historyDayAction.breakDay`; the day's current state wears the ink ring.
  A tap runs `store.correctPastDay`. The old correction sheet is gone: Home's
  pack card no longer opens a missed day (ENG-257, ENG-265).
  `HistoryDaySlot.swift`, `Models/DayCorrection.swift`.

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
- `flows/history-fold.flow` folds by a real pull and by the grabber, checks
  the week row and the list, selects and corrects a day from the list, pages
  the month while folded, opens by a pull down, runs the Reduce Motion path
  (`rm=1`), and shoots the folded list
  for pills from before Pillie, a first day (no list) and a passed break.
- `flows/history-fold-rtl.flow` folds, selects from the list and opens in
  Arabic.
- `flows/history-month-paging.flow` checks that only the month on screen is
  in the accessibility tree, open and folded, pages with Reduce Motion
  (`rm=1`, a fade in place), and pages right to left in Arabic, where a swipe
  to the right shows the next month as in the Cycle day sheet.
- `flows/history-fold-motion.flow` holds the fold at ten progresses with
  `pillie://debug/history-fold?p=<0...1>` and records a real pull each way.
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
- The fold's pan begins only inside the white card: a pull up while open, a
  pull down while folded and the page is at its top. Any other vertical drag
  scrolls the page. `/history-fold` and the fold state outlive a
  `/history-state` reseed; open the month before changing seeds.
- Writing `ReduceMotionEnabled` to the simulator's accessibility defaults did
  not reach the app on an earlier runtime. On Dec 1 2026 (ENG-273) writing it
  before `launch` did reach it once: a 50 pt pull folded the month. `pillie://debug/history-fold?rm=1` makes
  the fold take its Reduce Motion path instead.
- Folded, the weeks that left keep their day buttons (rebuilding them dropped
  frames when a fold landed) and are gated with `allowsHitTesting(false)` and
  `accessibilityHidden(true)`. `axe` still lists those buttons, so a flow cannot
  assert they are gone: assert that a tap where one sits selects nothing. VoiceOver
  on a phone is the real check. Moving `accessibilityHidden` onto the day buttons
  and posting a layout-changed notification on landing did not change what `axe`
  lists, and cost 10 to 12 dropped frames in the fold probe (ENG-273), so neither
  shipped.
- The neighbour months the pager keeps off screen are hidden with UIKit's
  `accessibilityElementsHidden`, which `axe` honours: `history-month-paging`
  asserts they are gone.
- Folded, the list runs under the tab capsule. Scroll a row clear of it before
  tapping it by id, or the tap lands on the capsule.
- The month drag only recognizes a horizontal pan that starts inside the week
  rows; a swipe elsewhere scrolls the page.
- `/history-state` replaces every pack; run it after `/fixed-now`, since the
  seed counts days back from the pinned clock.
