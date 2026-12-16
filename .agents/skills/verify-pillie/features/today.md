# Today

Today is the home tab. Since ENG-259 it is the A2 frame, top to bottom:
the header (date, avatar, "Today" and the streak chip), the trial chip, one
slot that holds a single strip, the card (pack for pills, countdown for patch
and ring) painted in its state colour, and the blocking line under the card.
The state is one value, `HomeScreenState` (`Views/Home/HomeScreenTypes.swift`).

## Sub-features

- `today-open` shows the home tab after launch. Every method logs from the
  card's own button (pill ENG-263, patch and ring ENG-267). There is no
  floating button and no status card: the time lives on the card.
- `today-header` shows the date, the avatar (`#developerMenuAvatarButton` in
  Debug) and "Today" with `#homeStreakChip` ("Your streak, N"). A streak of
  zero has no chip (ENG-256); it appears with the first check-in.
- `today-slot` shows the first strip that applies, in `HomeStrip.first`
  order (ENG-264): "Reminders are off" (`#homeRemindersOffStrip`, only while
  notifications were refused before the first reminder), Plus setup, "App
  blocking isn't set up", "App blocking is off" (Plus ended). Never two at
  once. There is no supply strip: every card starts its
  new pack or cycle from its own button (ENG-256, ENG-267). Every strip is one
  `HomeStripRow` (board "A2 · States and modules"): a round mark, a title, one
  line, one action. A strip fades where it stands while the card moves into or
  out of its place; nothing animates while the app is in the background. The
  first reminder is not a strip: it lives in the card's tag (ENG-256).
- `today-card-tone` paints the pack card coral when a pill is due, amber when
  late, sage once taken, lavender on a break with nothing to take
  (`HomeCardTone`). The patch and ring card follows the same colours from its
  own state (`HomeCountdownProgress.tone`): sage on days with nothing to do,
  lavender for the week off.
- `today-blocking-line` (`#homeBlockingLine`) sits under the card while app
  blocking is on and opens the blocked-apps editor. It counts the picks as
  Settings does ("4 apps and 2 categories", `PausedAppsWording`) over "stay
  paused until you check in" ("stays" for one pick). With apps picked and the
  switch off it reads "App blocking" over "Off" (`HomeBlockingLineState`), so
  a Plus user always sees what blocking is doing.
- `today-pill-pack-card` shows the A2 pack card for pill users
  (`HomePackCard`, ENG-263): "Pill 17 of 28" title, a white tag
  (`#homePackDueTag`) reading "Due 8:00 AM", "Due today" when setup ended
  after the day's reminder, or the bell and "First reminder 8:00 AM" until the
  first reminder goes out (ENG-256). Under it the weekdays (today's bold),
  the round blisters with today ringed and the hand badge, and the dark
  `#homeTakeButton` "Take pill N" ("Take sugar pill N" on a sugar day). When
  the card runs past the tab capsule the button rides 10 above the capsule
  and the pack slides under it. At the five accessibility sizes the button
  sits under the tag, above the pack. The "…" glass menu (`#homePackOptions`)
  has Change pack type (`#homePackChangeType`, the onboarding pack sheet) and
  Start new. The other states (ENG-265, board "A2 · States and modules"):
  late is amber with an amber "Late" tag (`#homePackLateTag`) beside the title
  and "Still time, until 8:00 AM tomorrow" with an ink i (`#homePackLateInfo`)
  that opens the 24 hour sheet; missed yesterday stays coral with "Pill 16 not
  checked in yesterday" and a faded, dashed pill that is not a button
  (ENG-257); taken is sage with "Taken today at 8:02 AM", a green ring and a
  check badge, and under the pack "Next one tomorrow at 8:00 AM"
  (`#homeNextNote`; "Break starts tomorrow" before a week with no pills) with
  Undo (`#homeUndoButton`); a sugar pill day stays coral with "Pill 24 of 28 ·
  new pack Sunday"; a break day is lavender with "Nothing to take · new pack
  Sunday" and no button. Coral going amber drifts over 400 ms; other colour
  changes take 250 ms. On new pack day the card shows the next pack
  sealed with pill 1 ringed, and "Take pill 1" starts it and takes the pill.
  A log pops today's tile once Home is visible again. `pillie://debug/pack-card`
  opens with every A2 card (due, 375 wide, late, missed, taken, sugar, break,
  taken on the last pill before a week off, new pack day, first reminder, due
  today, 21 then a week off, 24 + 4, long pack).
- `today-countdown-card` shows the A2 patch and ring card
  (`HomeCountdownCard` -> `CountdownCard`, ENG-267, board "A2 · Patch and
  ring · Home card (ENG-249)"). The real patch or ring sits on a white dish
  (the pouch while a new one waits: before it goes on, and through the week
  off). On days with nothing to do one bead per day circles the dish (7 for
  a patch or the week off, 21 for a ring), the countdown reads beside it
  ("4 days / until you change it", `#homeCountdownDays`) and the white tag
  (`#homeCountdownTag`) says when the next task is ("Nov 21 · 8:00 AM"). On a
  task day the dish sits in today's dark ring with the tap badge, "Today"
  (`#homeCountdownHeadline`), the "Due 8:00 AM" tag, and the dark
  `#homeTakeButton` ("Apply patch 1", "Change to patch 3", "Remove patch 3",
  "Insert a new ring", "Remove ring"); tapping the dish (`#homeCountdownDial`)
  does the same. Late is amber with "Until tomorrow 8:00 AM" and the ink i
  (`#homeCountdownLateInfo`); overdue is amber with a dashed ring and "Was
  due yesterday"; logged is sage with a green ring and check, and "On today"
  with Undo (`#homeUndoButton`). The strip along the bottom shows Patch 1, 2,
  3, Off, New pack (or In, Out, Back in), each step
  `#countdownMilestone.<cycle day>`. On new pack day one tap starts the new
  cycle and logs patch 1 or the new ring. The "…" glass menu
  (`#homeCountdownOptions`) has Start new.
  With `pillie://debug/missed-dose?switch=on` (ENG-321, board 5) one slot under
  the header asks about a task that was due and has no check-in: the white
  `#missedDoseNote` ("Did you change your patch on Monday?", "Yes, on Monday" /
  "Not on Monday"). "Yes" marks the task on its own day; "Not" writes the answer
  and opens the missed dose page on that task ("Patch 3 · due Monday"). After
  "Not", and after a late log, the slot holds the ink chip `#missedDoseChip`
  until midnight ("Patch 3 missed · Get help" / "1 day late · Get help", the
  second beside Undo). A missed task past its catch-up window and still unanswered keeps its
  dashed step, which becomes a button (value "Missed") that asks its question
  again, naming the date once the due day is more than six days back. On the new
  cycle's question the card offers nothing of its own: no `#homeTakeButton` and
  no `#homeCountdownDial`. Start new stays in the menu, which also gains "Patch
  came off?" / "Ring came out?", opening the page as "Your patch" / "Your ring".
- `today-mark-taken` is the real user path: tap the card's button, then
  Shake to Confirm (or its tap-to-confirm fallback), which marks today
  taken. Undo on the taken card undoes it.
- `today-blocking-card` shows `homeBlockingStatusCard` ("App blocking isn't
  set up", underlined "Set it up"; free accounts read "Add app blocking")
  while app blocking isn't set up yet. The whole strip
  (`#homeBlockingStatusCardCTA`) opens setup. Its X hides it until a check-in next goes late or is
  missed, when the setup card comes back once; a second X is final
  (`BlockingCardDismissal`). The locked card a free account sees stays away
  after one X. During the trial the card still waits for a finished Plus
  setup sheet and trial day 3.
- `today-protection-off` shows `homeProtectionOffCard` ("App blocking is off",
  "Your setup is saved", `#homeProtectionOffCardCTA` "Turn Plus on") once Plus
  Access ends for a user who had saved blocker config. Persistent, no dismissal.
- `today-refill-banner` no longer shows on Home: a finished pack or cycle
  restarts from its card's button (ENG-256, ENG-267).
- `today-review-ask` has no card on Home (ADR 0010). Apple's review prompt
  asks on its own at three moments, each once per install and at least 14
  days after the last: the gift's thank-you closed, a check-in on Home that
  brings the streak to the method's threshold (pill 3, patch 1, ring 2), and
  a check-in on Home the day after the first seed went in. It asks only once
  nothing has covered the screen for two seconds: the shake screen's way back
  and the What's New panel hold it. Debug builds ask only after
  `/review-ask` armed them; the invisible `#reviewAskDebug` marker then reads
  "Review ask: armed", "waiting", a moment (`gift_claimed`, `early_streak`,
  `first_seed`), "none" or "gave up".
- `today-trial-indicator` shows `#trialIndicator` during an active Reverse
  Trial and opens `TrialStatusSheet`. It reads a plain countdown ("14 days
  left") until blocking is on, then "Plus is on · …".
- `today-trial-sheet` is status and commerce only: countdown hero, expiry
  date, a 14-day bar, a "What happens next" timeline (day-10 and day-13
  notices, then the expiry day), and the quiet `#trialKeepPlus` buy-early CTA.
- `today-plus-setup` shows `#plusSetupStrip` in the slot during
  the trial until setup is complete or the sheet reaches Done. It opens the
  Plus setup sheet: Blocking, Messages, Reminders (inline
  `#plusSetupIntervalMenu` / `#plusSetupRepeatsMenu`), then Done. Steps carry
  `#plusSetupStep_<name>`, buttons `#plusSetupSkip` / `#plusSetupPrimary`,
  and Done `#plusSetupDone`. While the trial runs, the strip replaces the
  "You haven't set up app blocking yet" card.
- `flows/missed-dose-matrix.flow` (ENG-323): the edge pass the other missed dose flows
  leave out. German and Finnish at the largest text size (the pill question,
  then the page for a country with no link), New Zealand for a pill
  (Healthify) and a ring (no link), and "Your pill" for a country the link
  table has no row for.
- `today-missed-dose-page` (ENG-315, behind `MissedDoseSwitch`, on since
  ENG-323): "It happens. Here's where to check." Names what was missed, then
  one white ticket with a row per public source for the country and method
  (`#missedDoseSource.<url>`, opens Safari), "Ask a pharmacist", the leaflet
  where there is no link, and the country helpline (`#missedDoseHelpline`,
  AU/NZ). `#missedDoseClose` closes it. Debug link
  `pillie://debug/missed-dose/page?country=CA&label=pill&n=17&ago=1`
  (`label` pill, pills, new_pack, patch, patch_off, new_patch, ring_out,
  new_ring, your_pill, your_patch, your_ring; `country=none` for no country).
  The cards reach it through the ink chip `#missedDoseChip` (below).
  Any screen opens it through `\.openMissedDosePage`; the root presents it.
- `today-missed-dose-pill-question` (ENG-318, behind `MissedDoseSwitch`): the
  white note `#missedDoseNote` under the pill card's header asks about the
  newest pills with no check-in ("Did you take pill 9 yesterday?", "pills 8
  and 9", "pills 5 to 9"). `#missedDoseNoteYes` fills them as a History fix
  would; `#missedDoseNoteNo` keeps them missed, counts the day for the garden
  and opens the missed dose page. Debug link
  `pillie://debug/missed-dose/pill?log=TTTTTTTMM` (`T` checked in, `M`
  nothing logged, `X` nothing logged and answered "Missed it", one letter per
  day from pill 1; `kind=none` for a week with no pills).
- `today-missed-dose-after-answer` (ENG-322, behind `MissedDoseSwitch`, on
  since ENG-323): after "Missed it" the pill card's one line slot holds the
  ink chip `#missedDoseChip` "Pill 9 missed · Get help" ("Pills 8 and 9
  missed", "Pills 14 to 17 missed"), a dashed hollow ring before the words; one
  tap reopens the page. VoiceOver keeps the full sentence ("Pill 9 missed
  yesterday", then the weekday, then the date) with "Get help" as the hint. It leaves at midnight and never comes back the
  next day. That slot is `PillCardLine`: today's late line (ENG-319) first,
  then this one, then a new pack that was never started (ENG-320); while this
  one shows, the header drops its own "Pill N not checked in yesterday". From
  the next day a hollow pill is its own way in (`PillStore.hollowPillTaps`):
  a day answered "Missed it" opens the page for that pill, and a day the
  rules let go asks its question again inside the card, where "Took it" goes
  through the same answer path as the note. A day corrected to taken in
  History stops being hollow and stops taking taps. `#homePackWhereToCheck`
  in the pack menu and `#settingsMissedDoseRow` in Settings reach the page
  with no dose named ("Your pill", "Your patch", "Your ring"), and those two
  bring it up from below rather than growing it out of a card. `log=…X…` on
  the pill debug link seeds a day already answered "Missed it".
- `today-new-pack-late` (ENG-320, behind `MissedDoseSwitch`, on since
  ENG-323): once the due day's window closes with no pack started, the pill
  card draws the next pack, replaces the due time with "Was due yesterday"
  (then the weekday, then the date) and asks "Did you start your new pack on
  Sunday?" in `#missedDoseNote`, with no take button until she answers.
  `#missedDoseNoteYes` ("Yes, on Sunday") starts the pack on its due day and
  takes every day from it to yesterday, as a History fix does, so the streak
  and the garden count them. `#missedDoseNoteNo` ("Not on Sunday") keeps the
  due day, opens the page named "New pack · due Sunday", and leaves the line
  `#missedDoseChip` ("Pack due Sunday · Get help", the date past six days) on
  the card until pill 1 is
  checked in, which starts the pack that day. Debug link
  `pillie://debug/missed-dose/new-pack?late=1&active=21&break=7&answer=not`
  (`late` is how many days ago the pack was due, `answer=not` answers it
  already). Pin the clock with `/fixed-now` first, past the reminder hour.
- `today-late-three-hours` (ENG-319, behind `MissedDoseSwitch`, on since
  ENG-323): a dose reads on time for three hours after its reminder
  (`LateGrace.threeHours`). Until then the card keeps its colour and its due
  tag, with no Late tag. At three hours the amber card and the ink chip
  `#missedDoseChip` "3 h late · Get help" arrive together on Drift, 400 ms: the
  white due tag fills with ink and its words swap, with the info button
  `#homePackLateInfo` beside it. The hours count up with the clock. A check-in
  that late turns the card sage and the chip to "Taken 3 h late" until
  midnight, whole hours rounded down. One tap on the chip opens the page as
  "Your pill", "Your patch" or "Your ring"; while late the page keeps the
  card's amber, and the chip travels into the page's label. VoiceOver reads
  "Over 3 hours late" / "Checked in 3 hours late". No line on a day the time zone changed, or when the
  check-in came from before ENG-313. Every pill, patch and ring task follows
  the rule. With the switch off, late starts at the reminder as it does today.
- `onboarding-taken-at-setup`: only a check-in in the app (Home, shake to take,
  the reminder's Complete) can read "Taken N h late". "Yes, I took it" in
  onboarding or in Settings' pack setup marks the dose taken with no check-in
  time, so Home shows pill 12 "Taken today" with no time and no `#missedDoseChip`. A check-in on the
  first day of a pack set up after that day's reminder has no lateness either,
  as the amber state already skips that day.

## How to get to it (user POV)

- Launch the app. Today is the default tab.
- Tap the card's button ("Take pill N", "Change to patch 3", "Remove ring")
  to log today's dose. Plus users confirm
  with a physical shake, or its "Tap to check in instead" fallback for
  accessibility.
- Tap Undo on the taken card to undo a mistaken tap.
- Tap the small trial chip near the top (only visible during an active
  Reverse Trial) to open its status sheet; its own "Keep Plus" button is a
  real, quiet buy-early entry point.
- Tap "Set up app blocking" on the blocking card, or a card's own CTA, to
  continue those flows — out of scope here, see Gotchas.

## Driving it with flows

- `flows/today-home.flow` — `fresh` + `/plus-home` for a deterministic
  day-1 due pill (a fresh pack always starts untaken). Proves the header
  with no streak chip, the blocking card alone in the slot, and the pill pack
  card (amber once the pinned clock makes pill 11 late). Then marks the pill taken through the real path
  (`#homeTakeButton` -> Shake to Confirm -> its tap fallback), proves the taken
  state and the streak chip, and undoes it.
- `flows/today-trial.flow` — `/trial-eve-of-break` for the pack's last
  pill before the break week, then `/trial-clear` + `/trial-grant` +
  `/trial-age?days=5` for a deterministic mid-trial day. Proves
  `#trialIndicator` and `TrialStatusSheet` in both states. Never taps
  `#trialKeepPlus`.
- `flows/today-plus-setup.flow` — `/trial-activation-hub?state=unconfigured`
  for a 0/3 strip and countdown badge, then Skip through Blocking and
  Messages, change the interval on Reminders, Save, prove Done, and prove the
  strip is gone. FamilyActivityPicker never returns tokens on a simulator,
  so Blocking is skipped, not completed.
- `flows/today-plus-setup-onboarding.flow` — `/trial-activation-hub?state=partial`
  stands in for finishing onboarding with blocking on. Proves the strip reads
  1 of 3 and the sheet checks Blocking but not Reminders, since the default
  follow-up nudges are not a choice the user made.
- `flows/today-review-ask.flow` — `/review-ask?streak=2` seeds a free pill
  user two days in. Proves the old card's title is gone, then one check-in
  on Home asks for `early_streak` and shoots Apple's sheet over Home.
- `flows/today-review-ask-gap.flow` — the streak asked 13 days ago and a
  sample garden (`/garden?days=12`) holds plants from before today: a Plus
  check-in through the shake screen asks nothing. With the ask moved to 14
  days ago, undo and check in again: the seed asks.
- `flows/today-review-ask-seed.flow` — pins the clock, plants a daisy in a
  fresh garden and checks in the same day: nothing asks. The next day's
  check-in asks for `first_seed`.
- `flows/today-review-ask-gift.flow` — claims the early gift, lets What's New
  become due, and closes the thank-you. The panel holds the ask (a shot 3 s
  in shows no sheet); closing it asks for `gift_claimed`.
- `flows/today-slot-strips.flow` — every strip in the slot on real Home, one
  at a time (ENG-264): "App blocking isn't set up" (`/plus-home`, also in
  German and Japanese), Plus setup over blocking
  (`/trial-activation-hub`), "App
  blocking is off" (`/trial-end-paywall?terms=soft&cohort=blocker&picks=4,2`,
  then the wall's close button). A patch cycle that has run out
  (`/routine-day?method=patch&day=28`, then one day later) shows no strip:
  the card's "Apply patch 1" starts it (ENG-267). German and Japanese shots
  for each strip with words that can wrap, and new pack day's card after an
  Arabic launch for right to left (still no strip). "Reminders are off"
  is in `today-first-reminder-denied.flow`.
- `flows/today-first-reminder.flow` — real onboarding on pill 1 with "Not yet"
  at a pinned 12:30 PM and an 8 PM reminder. The card's tag reads "First
  reminder 8:00 PM" with the bell, and `#homeTakeButton` goes through shake confirm to the logged state
  ("Taken today" on the card).
- `flows/today-first-reminder-due.flow` — the same onboarding at a pinned
  9 PM with an 8 AM reminder (ENG-163). Pill 1 is already past its reminder,
  so the planner's catch-up reminder fires within a minute. Today shows the
  normal Take state, with no "Your first reminder" line, and the tag reads "Due today": the first day
  is never late. The flow ends by dumping pending notifications
  to `app.log`.
- `flows/today-first-reminder-denied.flow` — the same onboarding as
  `today-first-reminder.flow`, but the notification prompt is denied
  (ENG-169). The card shows the normal "Take pill 1" and a "Due 8:00 PM"
  tag, and the slot holds the "Reminders are off" strip ("No nudge at
  8:00 PM") with a dark `#remindersOffTurnOn` button, then the same strip in
  German and Japanese.
  The flow does not tap the chip: the simulator's Settings reopens wherever
  it was last left.
- `flows/today-pack-card.flow` — the pack card's last hormone pill, sugar
  week, and new pack day via `/trial-eve-of-break`, `/trial-break-week`, and a
  pinned `/fixed-now` one day later. An unlogged sugar pill closes as a
  break, so the day after never reads as missed. New pack day shows "Pill 1
  of 28" and "Take pill 1", which starts the pack and logs pill 1.
- `flows/today-tap-pill.flow` — tapping today's pill on the pack takes it:
  `#packTile.21` opens the shake screen and logs pill 21, a sealed pill ahead
  does nothing, a taken pill is not a button (Undo stays the way back), and on
  new pack day `#packTile.1` starts the pack and logs pill 1.
- `flows/today-pack-card-states.flow` — one shot per A2 card state from
  `pillie://debug/pack-card?card=<id>` (due, late, missed, taken, sugar,
  break, taken on the last pill before a week off, new pack day), the taken
  and late cards in Arabic, then real Home on a late pill with
  `picks=4,2` ("4 apps and 2 categories / stay paused until you check in")
  and `picks=1` ("stays paused").
- `flows/missed-dose-page.flow` — the missed dose page for Canada, the US
  (two links), the UK ring, Australia (helpline), an Australian patch with
  no link, no country, and French in Canada; then Close.
- `flows/missed-dose-page-large-text.flow` — the same page at the largest
  text size, scrolled to its fine print.
- `flows/missed-dose-pill-question.flow` — board 1: one pill, two, a range,
  "Took them all" then History, "Missed a pill" opening the page for pills 8
  and 9, the lavender card after pill 21, more than seven in a row, and the
  old "not checked in yesterday" line with the switch off.
- `flows/missed-dose-pill-question-large-text.flow` — the note at the largest
  text size with its answers stacked.
- `flows/missed-dose-after-answer.flow` — board 3A, 3B and 3C: "Missed it"
  leaving "Pill 9 missed yesterday" in the card's line slot for the rest of
  the day, the line reopening the page, the next day with the line gone and
  pill 9 hollow and tappable straight to the page (`log=…X…`), then nine
  pills in a row where no note asks: a tap on pill 8 brings its own question
  back and "Took it" fills it, through to History. Ends with the switch off.
- `flows/time-zone-strip.flow` — after a time zone change the reminder keeps
  its moment: the strip above the pack names the new time, the sheet offers her
  old time only when it is earlier (with the hours apart), and always ends with
  the instructions line. Moves with `pillie://debug/time-zone?id=…`.
- `flows/missed-dose-line-leaves.flow` — the line "Missed it" leaves goes once
  today's pill is checked in, a tapped hollow pill's "Missed it" leaves no
  line, and a question a tap brought back goes with today's check-in.
- `flows/missed-dose-ways-in.flow` — board 3D, 3E, 3F and 3G: the pack menu
  row `#homePackWhereToCheck`, the Settings row `#settingsMissedDoseRow` with
  its country sub-line, the page as "Your pill" from both, History's
  `#historyWhereToCheck` on a missed day and the correction to taken that
  clears it, then the menu and Settings rows on a patch and a ring routine.
- `flows/missed-dose-page-frames.flow` — frames and an MP4 for the three ways
  into the missed dose page (pack menu, the card's "Missed it", Settings),
  each opened and closed under the frame watch. Sum with
  `Pillie/scripts/frame-watch.py`.
- `flows/today-frames.flow` — frames on Home with the frame watch on: tabs by tap and
  by dragging the capsule, Home scrolled, the pack menu, the pack type sheet, Take, two
  shakes, the check-in landing, and Undo. The tour runs twice (`note second pass`).
- `flows/missed-dose-after-answer-large-text.flow` — the line, a tapped
  hollow pill, the Settings row and the History row at the largest text size.
- `flows/missed-dose-new-pack-late.flow` — board 4E and 4F: Monday 2 Nov 2026
  08:05 with the pack due Sunday, the question with no take button, then
  "Yes, on Sunday" leaving pill 2 for today, the streak chip and History.
- `flows/missed-dose-new-pack-not-started.flow` — board 4G and 4H: "Not on
  Sunday" opening "New pack · due Sunday", the line it leaves on the card and
  reopens the page from, then "Take pill 1" starting the pack today.
- `flows/missed-dose-new-pack-large-text.flow` — the question and the line at
  the largest text size.
- `flows/today-late-missed.flow` — pins the clock to midday, then
  `/trial-eve-of-break` leaves pill 21 untaken past its reminder: the tile is
  late, the "Late" tag shows and the line reads "Still time, until 8:00 AM
  tomorrow". One live day later (`/fixed-now`) pill 21 is missed ("Pill 21
  not checked in yesterday"). Tapping its tile `#packTile.21` does nothing:
  a missed day stays missed on Home (ENG-257); History corrects it.
- `flows/today-late-three-hours.flow` — pill 18 of 28 with `MissedDoseSwitch`
  on and the clock pinned one hour, then 2 h 59, then 3 h past an 8:00 AM
  reminder: coral with "Due 8:00 AM" twice, then amber with the Late tag and
  "Over 3 hours late". The line opens the page as "Your pill". A check-in at
  3 h turns the card sage and keeps "Checked in 3 hours late"; past midnight
  the line is gone. Ends with the switch and the clock off.
- `flows/onboarding-taken-at-setup.flow` — onboarding at 6:03 PM Toronto on
  an 8 AM reminder: pill 12 with "Yes, I took it" lands on Home taken with no
  `#missedDoseChip`. A second install answers "Not yet", then checks in on
  Home, and still no chip. Ends with the clock off.
- `flows/today-blocking-card-return.flow` — on a Plus patch routine, the X
  hides the blocking card, a late change one live day on (`/fixed-now`)
  brings it back, and after a second X a missed change and a later late
  removal leave it away.
- `flows/today-late-explainer.flow` — the same late pill 21: the ⓘ
  `#homePackLateInfo` after the late line opens the 24-hour explainer
  `#doseWindowExplainer` ("Each pill gets 24 hours.", 8:00 AM today to
  8:00 AM tomorrow, "Still pill 21" under midnight). Past midnight it reads
  "8:00 AM yesterday" with the hours left. A late patch change shows the same ⓘ
  `#homeCountdownLateInfo` after the late tag. "Got it" closes the sheet.
- `flows/today-change-pack.flow` — the "…" menu's Change pack type opens
  the pack sheet, then the Settings "Clear your history?" confirmation.
  Cancel keeps the pack; Reset & Save starts the new pack at pill 1 today.
  Started before the day's reminder, pill 1 belongs to that reminder and is
  not late.
- `flows/today-patch-countdown.flow` — `/routine-day?method=patch&day=N`
  plus `/fixed-now` walks the patch card on real Home: patch on (day 11),
  change day before the reminder, late change, changed through the real
  button ("On today"), Undo, overdue the next day (the button still reads
  "Change to patch 3"), take-off day, patch-free week, and new pack day,
  where one tap applies patch 1.
- `flows/today-ring-countdown.flow` — the same for the ring: ring in, out
  day, late out, logged out, ring-free week, new ring day (the day-29
  reinsert, then logged, which starts the next cycle), day 30 new cycle due
  started and logged in one tap, and an overdue insertion.
- `flows/today-patch-ring-card-states.flow` — one shot per board state from
  `pillie://debug/countdown-card?card=<id>`, 350 wide like the board: patch
  on, change day, late, changed, take-off day, patch-free week, new pack day,
  overdue; ring in, out day, late, logged, ring-free week, new ring day.
- `flows/today-patch-ring-card-rtl.flow` — four of those cards in Arabic,
  launched with `-AppleLanguages "(ar)"`: the strip and the beads run from
  the right.
- `flows/today-ring-start-day.flow` onboards a ring routine answered "Not yet"
  with an evening reminder and, before that reminder, logs the day-1 insert
  from the card's button under the "First reminder" tag. The streak starts
  at 1.
- `flows/today-ring-new-cycle-streak.flow` — logs a ring insert and removal,
  then the on-time day-29 change: Home's streak chip reads 2, the shake
  screen's week (`#shakeWeekRow`) ends on "3 days in a row", and Home reads 3
  once the new cycle starts.
- `flows/today-catch-up.flow` — a missed patch change stays loggable from
  Home until the next task day: day 16 reads Overdue with "Change to patch 3"
  on the card's button, the Shake fallback logs it late ("On today"), Undo
  restores Overdue, day 17 shows "Was due Sep 28" and logs again, and the History
  day card for the missed day says "Checked in 2 days late" (in `#historyDaySlot`)
  while the day stays "Missed".
- `flows/today-cycle-question-patch.flow` — board 5 on the patch card, with the
  ENG-312 switch on: the note asks about Monday's unlogged change beside the
  "Was due yesterday" tag (5A); "Yes, on Monday" turns the card sage and counts
  to take-off (5B); "Not on Monday" opens the page on "Patch 3 · due Monday"
  (5C) and leaves "Patch 3 was due Monday · Where to check" on the overdue card
  (5D); a change logged late through the real button and Shake fallback reads
  "Changed 1 day late" (5E); a change left missed past its window keeps a dashed
  step that is a Button with the value "Missed", and tapping it asks again
  naming the date, "Did you change your patch on Sep 28?" (5H); Cycle options
  carries "Patch came off?" under Start new and opens the page as "Your patch"
  (5I). Last shot: the note at the largest Dynamic Type.
- `flows/today-cycle-question-ring.flow` — the same for the ring: the take-out
  question (5F), "Not" three days late opening "Ring out · due Monday" and
  leaving "Your ring was due out Monday" with day 29 still on the strip, the new
  ring's question on cycle day 30 with no `#homeTakeButton` and no
  `#homeCountdownDial` (5G), "Ring came out?" in the menu under Start new (5I),
  and "Yes, on Sunday" starting the cycle on its due day, so today is day 2
  ("20 days / until it comes out").
- `pillie://debug/countdown-card` opens a gallery of the 14 board states
  built from fixed `HomeCountdownProgress` values; `?card=<id>` shows one.
- `flows/today-long-pack.flow` — onboarding picks a Custom 88 + 3 pack, then
  Home opens its card on the page with today ("Weeks 5 to 8 of 13"). The last
  page shows the pack's last four weeks ("Weeks 10 to 13 of 13", ENG-253).
- `flows/today-scroll-perf.flow` — restarts the pack at pill 1 so a pill is
  due, then `frames homescroll` scrolls Home down and up at the largest
  standard text size, where the card runs past the tab capsule and
  `#homeTakeButton` rides 10 above it. `frames.json` holds the dropped frames;
  the shots show the button riding over the pack and back in its place.
- `flows/today-sugar-pill.flow` — a 21 + 7 sugar day is due ("Take sugar pill 7"),
  logs, undoes and logs again without moving the streak; History reads the
  open sugar day as "Today" (never "Break") and as "Done" once taken; a
  21 only pill-free day stays "Nothing to take".
- `flows/today-notification-complete.flow` — `/notification-complete` runs
  the reminder's Complete action while Home is open; the CTA and pack card
  both flip to taken.
- `flows/shake-confirm-stages.flow` steps the shake confirm's stop-motion clip
  for every method (pill with and without a streak, patch apply, change and
  remove, ring insert and remove, sugar pill), one shot per shake, then the ending, where the shake dots become the
  last seven days (`#shakeWeekRow`) under "Day 1" or "N days in a row". A tap
  on `#shakeConfirmStage` counts as one shake.
- `flows/today-shake-quit.flow` — leaving the app during the shake screen's ending hold keeps the check-in.
- `flows/today-shake-transition.flow` — the Home card squeezes into the shake
  screen's circle and back (ENG-266, A3 · The circle): open, Cancel
  (`#shakeCancel`, or the corner `#shakeClose`) back to the same due
  card, then a check-in that lands on the taken card, for a pill, a patch
  (also opened from `#homeCountdownDial`) and a ring. The cover
  arrives with no slide: the screen content fades in from 160 ms, so wait on
  `#shakeConfirmStage` before a shot.
- `flows/today-shake-perf.flow` — `frames shake` runs the app's own probe over
  open, cancel and check-in three times each (`shake-open`, `shake-cancel`,
  `shake-done` in `frames.json`).
- `flows/today-shake-straddle.flow` — the shake cover opens on pill 21 a
  minute before the 8:00 AM reminder, and `/fixed-now` moves the clock past
  it under the cover. Confirming still logs pill 21 (its tile reads Taken),
  and sugar pill 1 stays due with no "not checked in yesterday" line.
- `flows/smoke.flow` covers the floating tab capsule (Today/History/Settings)
  with `/plus-home`. The tabs have no visible text: find them by label
  ("Today", "History", "Settings") or by id (`#tabBarToday`, `#tabBarHistory`,
  `#tabBarSettings`), and the selected one carries the selected trait
  (`Views/Components/PillieTabBar.swift`, `TabCapsuleView.swift`).
- `flows/today-blocking-line-off.flow` — the line under the card with the
  blocking switch on, off (through the editor the line opens) and on again.
- `flows/today-trial-large-text.flow` — the trial status sheet at
  accessibility-large text scrolls: the title is whole and Done is reachable.
- `flows/today-garden-card.flow` — the garden card under the pack (ENG-297, board sections 1, 3
  and 4), shown while the garden is neither hidden nor locked. The
  card is one button, `#homeGardenCard`, that opens the Garden tab; its label holds the title,
  the seeds and the row ("Can’s full", "3 plants still to go", "Water"). The row is the tray's hint
  as Home says it (`HomeGardenRow`): before the pill, can full, all watered, missed days,
  resting, the dead wall, nothing planted ("You have 5 seeds", Open), waters itself. A hidden garden has no card. The
  shelves are one picture (`HomeGardenPicture`), drawn again only when the garden changes and
  Home is the tab on show. The pack keeps its frame: after the flow,
  `Pillie/scripts/compare-ax-frames.py .../NN-pack-with-card.ax.txt .../NN-pack-without-card.ax.txt
  homeTakeButton homePackOptions homePackLateTag` prints both frames and fails when they
  differ. Run it on the iPhone 16e too (`PILLIE_SIMULATOR_UDID`). Frame timing: `frames
  homescroll` with the garden on, against the same run with it off.
- `flows/tab-root-tops.flow` — Today, History, Settings and Garden start at the same
  x and y (`PillieTheme.tabRootTopPadding`). `Pillie/scripts/tab-root-tops.py
  /tmp/pillie-flow/tab-root-tops` prints the frames and fails when they differ.
  Run it on the iPhone 16e too (`PILLIE_SIMULATOR_UDID`).
- `flows/tab-bar-rtl.flow` — the same capsule in Arabic: taps, edge swipes
  and drags along the capsule land on the tab in the mirrored order, and each
  shot shows the coral pill behind the selected tab.
  `flows/tab-bar-rtl-garden-hidden.flow` runs it with
  the garden hidden (ENG-299). It fails on `redesign` before ENG-299 too.
- `flows/tab-bar-drag.flow` — a finger moving along the capsule carries the
  pill and selects the nearest tab on release (feedback F7,
  `TabCapsuleTouchPad.swift`): Today to Settings in one drag, one tab back, a drag that
  returns to its tab, a drag past the end, plain taps, then a drag that starts
  on a tab that is not selected. `app.log` has one
  "tab drag crossed" line per tab crossed, which is the selection tick.
  Its drags go from tab button to tab button by id (`drag`), so they hold with
  four tabs. `flows/tab-bar-drag-garden-hidden.flow` runs the same story with the
  garden hidden (ENG-299): the three tabs keep their places.
- Not covered by an authored flow, and why: `ProtectionOffCard` needs an
  expired trial with a saved blocker config (reachable by combining
  `/trial-eve-of-break` with a larger `/trial-age?days=N`, past the 14-day
  clock); and `RefillBannerCard` needs the pack's last elapsed day (reachable
  via `/trial-break-week`, which lands on cycle day 28 of a 21/7 pack).

## Gotchas

- Shake detection cannot be driven on the simulator. Tap
  `#shakeConfirmStage` once per shake to step the stages, or
  `#shakeTapToConfirmFallback` ("Tap to check in instead") to finish at once.
- `homeBlockingStatusCardDismissed` is a persistent `@AppStorage` flag that
  survives `launch`, with `homeBlockingStatusCardDismissedAt` and
  `homeBlockingStatusCardReturned` beside it. Start a flow from `fresh`
  whenever it needs the blocking card in its default (not dismissed) state.
  A Plus flow that taps the X and then moves the clock to a later day with
  something late or missed gets the card back once.
- The review ask's marker reads the last calm moment only. Re-open
  `/review-ask` (it resets the marker to "armed") before a second check-in
  in the same flow if a wait could match the earlier result.
- `/trial-eve-of-break` and `/trial-break-week` are about the pill pack's
  break week (hormone-active vs. placebo days), not the trial clock. The
  trial counts 14 calendar days, so the break week does not pause it. Don't
  confuse them with `/trial-age`, which ages the Reverse Trial itself.
- `developerMenuAvatarButton` is debug-only. Do not treat it as a user path.
- Never tap `#trialKeepPlus` or any other purchase/subscribe control — they
  open `HonestPaywallHost`/StoreKit, which the simulator cannot complete.
- A fresh install's default pack lands on its break day ("Day 28 of 28", "Nothing to do today."). `today-home.flow` pins the clock and applies the `missedRecentDays` scenario to get a due pill. Verified live.
- Developer-menu row ids leak onto the row's child texts and icon. The runner taps the first on-screen match, so `tap --id developerScenario.<name>` works in a flow; raw `axe tap --id` would see 3 matches.

## New pack due, not started

- Once a pill or patch pack is over and the next one is not started
  (`PillStore.isRefillDue`), the planner stops dose reminders. It plans one
  `newPack` reminder a day for 3 days, with no follow-ups and no
  Complete action, then nothing. Settings, Supply reminder holds the switch
  (`#newPackReminderToggle`) and one "How often" stepper
  (`#newPackReminderCadence`): once, daily for 3 days, daily for a week, or
  every other day for a week (`ReminderSchedulePlanner.NewPackNudge.Cadence`).
  The pill's says "Time to start your new pack"; the patch keeps its own
  words. The supply reminder for the next cycle stays planned.
  The ring is untouched: logging the reinsert starts its next cycle.
- `flows/reminders-new-pack-nudge.flow` - pins 2027, moves one day past pill
  28 and dumps the pending requests to `app.log` at the defaults, at one
  day, and with the reminder off.
- `flows/today-after-midnight.flow` — after midnight and before the reminder, the taken card's note reads "Next one today at 8:00 AM".
