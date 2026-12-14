# History

History is the calendar tab (A2 redesign, ENG-260). Under the title it shows
stat chips, then one white card that holds the month and, under it, a day
card. Tapping a day shows it in the day card; a past day the user can still
correct gets taken / missed / break buttons there (ENG-268). Pulling the white
card up, or tapping its grabber, folds the month to one week and lists that
week's past days under the day card (ENG-269, feedback F4). Folded, a swipe
moves one week. A Today button in the card's header comes back to today.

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
- `history-week-pager` (feedback F4): folded, a second strip from the same
  pager (`unit: .week`) sits where the month's staying row landed, and a swipe
  on it moves exactly one week, mirrored right to left. A week that crosses a
  month edge shows all seven days (`HistoryWeekPage` draws each month's row,
  one over the other). The title and the chips name one month: a week inside a
  month names it, a week across two keeps the month already in the title,
  and the week holding today names today's month
  (`Services/HistoryWeekCursor.swift`). The chevrons still step a month; the
  strip slides to that month's resting week. Unfolding opens the titled month
  on the week that was showing.
- `history-today` (feedback F4): the "Today" capsule in the month card's
  header, id `historyToday`. Open, it slides to today's month; folded, to this
  week. It is there only away from today (another month when open, another
  week when folded). `HistoryTodayButton` in `HistoryDaySlot.swift`.
- `history-marker-legend` (parity Y5): a patch or ring month marks change days
  with a dot, and the change-day chip names it ("Change day" / "New ring
  day"), id `historyChip.change`. A pill month has no dot and no chip.
- `history-haptics` (feedback F9): a light impact when a fold lands either way
  and when a week or month page is decided (swipe release, chevron, Today).
  Nothing plays during a drag. A Debug build logs
  `history haptic: fold` / `history haptic: page` under category `haptics`.
- `history-day-slot` sits under the month and its grabber: today's pill and
  streak for the current and past months ("Pill 17 taken at 8:02 AM" once
  checked in; the time is `PillDay.takenAt`, stored from ENG-268 on), "Before
  your first pack" for a month before the first pack, and the next break for a
  month ahead. Id `historyDaySlot` (the date and title lines).
- `history-day-card` (ENG-268): tapping a day selects it (ink ring, cream gap;
  a missed day fills amber) and the day card shows that day. Tapping it again,
  or today, or paging goes back to today's card. Folded, that leaves the strip
  on the week it was showing. Days before pill 1 are not
  tappable (ENG-256). The title comes from `Services/HistoryDayFacts.swift`,
  resolved by `HistoryMonthSource.dayContent(for:)`.
- `history-fold` (ENG-269): a pull up on the white card, or a tap on the
  grabber (`historyFoldGrabber`, label "Show this week" / "Show the month"),
  folds the month to the selected day's week, or this week when nothing is
  selected. A pull down from the top of the page, or another tap, opens it.
  One progress value drives it (`Views/Calendar/HistoryFold.swift`, numbers in
  `Services/HistoryFoldGeometry.swift`): the finger sets it, a spring settles
  it, and layout changes only when the settle lands. With Reduce Motion
  nothing tracks: a 24 pt pull or a tap cross-fades. Folded, the week strip
  takes over from the month, which is out of VoiceOver's and the finger's
  reach. A month without today rests on the week nearest today.
- `history-day-list` (ENG-269, feedback F4): under the folded week's day
  card, the shown week's past days newest first. This week starts at
  yesterday; a week ahead, or one before the first pack, lists nothing.
  Rows read "Taken 8:04 AM" (the time only for doses checked in on their day),
  "Taken", "Missed" or "Break"; patch and ring days with no task are left out.
  A row is a button, id `historyListDay.<monthID>.<day>`, label the day
  ("Monday 16"), value the status. Tapping it selects that day as the month
  does. A first day has no list.
  `Views/Calendar/HistoryDayList.swift`, rows from
  `HistoryMonthSource.dayList(weekStarting:)`.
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
- `flows/missed-dose-ways-in.flow` (ENG-322, board 3D, behind
  `MissedDoseSwitch`) proves the day card's `#historyWhereToCheck` row on a
  missed day: it opens the missed dose page named for that dose, and
  correcting the day to taken drops the row, because the day stops reading
  missed. `flows/missed-dose-after-answer-large-text.flow` shoots it at the
  largest text size. Picking a missed day folds an open month to its week
  (Idriss, Dec 10 2026: the row gets room), so the row and
  `historyDayAction.*` clear the floating tab capsule.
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
  the week row and the list, selects and corrects a day from last week's list, pages
  the month while folded, opens by a pull down, runs the Reduce Motion path
  (`rm=1`), and shoots the folded list
  for pills from before Pillie, a first day (no list) and a passed break.
- `flows/history-fold-rtl.flow` folds, selects from the list and opens in
  Arabic.
- `flows/history-week.flow` (feedback F4) proves the folded list holds only
  the shown week's days, pages weeks forward across the November to December
  edge and back into October, taps a day on each side of the edge, checks the
  folded weeks are out of the accessibility tree, pages with Reduce Motion,
  captures the haptic log lines (`app.log`), and shoots the patch and ring
  legend.
- `flows/history-fold-other-month.flow` folds on a month other than today's
  and checks the strip and list hold only that month's days: with today on
  December 2, November folds onto the 22nd to the 28th (not its last row, which
  is this week) and January onto its first full week.
- `flows/history-today.flow` goes three months back and three ahead, open and
  folded, and returns with `historyToday`; the button is gone at today.
- `flows/history-week-rtl.flow` pages weeks in Arabic: a swipe to the right
  shows the next week.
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
- Folded, the month keeps its day buttons under the week strip (rebuilding
  them dropped frames when a fold landed). The whole month strip is hidden with
  UIKit's `accessibilityElementsHidden` on its controller's view, one flag that
  flips when the fold lands, and the week strip is hidden the same way while
  the month shows. `axe` honours that flag, so `history-week` asserts the
  folded weeks are gone. SwiftUI's `accessibilityHidden` on the rows or the day
  buttons did not change what `axe` lists and cost 10 to 12 dropped frames in
  the fold probe (ENG-273).
- The neighbour pages each pager keeps off screen are hidden the same way:
  `history-month-paging` asserts they are gone.
- Folded, the strip is the first week row's place, y about 356 on iPhone 17
  Pro. A horizontal pan pages whichever strip is at rest and nothing mid-fold;
  a swipe elsewhere scrolls the page.
- The haptic log line is Debug only and proves the code path, not the feel.
- `/history-state` replaces every pack; run it after `/fixed-now`, since the
  seed counts days back from the pinned clock.
- `flows/history-frames.flow` - frames on History with the frame watch on: the month paged
  by swipe and by button, a past day picked and corrected, the fold pulled and tapped, and
  the folded week paged. The tour runs twice (`note second pass`).
