# Settings

Settings is the third tab. It is where a person sets their method/schedule,
smart-reminder tuning, app blocking, subscription, and app language, plus two
support mailto rows and (debug builds only) the developer menu.
`Views/Settings/SettingsView.swift`.

## Sub-features

The root is the A2 redesign (ENG-261, Paper board "A2 · Touch, refined"): a
coral reminder card, then four groups of rows with a custom icon each. Rows
open their editor through one table, `SettingsDestination`
(`Views/Settings/SettingsDestination.swift`): its `presentation` says sheet
or push, and `SettingsView.destination(_:)` builds the screen. The root sits
in a `NavigationStack`, so a row can push a sub-screen; the tab pane's edge
swipe stands down while a screen is pushed (`TabPaneContainer.swift`).
Supply reminder and App blocking are sheets (feedback F3) built on
`SettingsEditorSheet` (`Views/Settings/SettingsSheetContainer.swift`): a drawn
grabber, the title, the clear glass close button (`#settingsSubScreenClose`),
as tall as their content. The one pushed sub-screen (Language) is built on
`SettingsSubScreen` (`Views/Settings/SettingsSubScreen.swift`): the clear
glass back button (`#settingsSubScreenBack`, VoiceOver "Back") and the title
stay pinned at the top while the page scrolls under them. The system
navigation bar is hidden; the left-edge swipe still goes back.

- `settings-open` selects the Settings tab; title `settings.navigation.title`
  -> "Settings".
- `settings-reminder-time` - the coral card (`#settingsReminderRuler`,
  `Views/Settings/ReminderTimeRuler.swift`) and its wheel
  (`ReminderTimeWheel.swift`, rules in `ReminderTimeWheelTypes.swift`,
  feedback F6). No thumb and no ends: a horizontal drag turns the wheel under
  a fixed pointer, one tick per minute, 10 pt apart, with a label every five
  minutes. It snaps to whole minutes, coasts after a flick (not after a release
  slower than 250 pt a second, and never with Reduce Motion), and saves once
  when it rests (`saveSettingsReminderTime`). Each minute crossed plays a
  selection tick, the hour a firmer one, and the rest a commit impact; a Debug
  build logs one `wheel settled=` line per rest (category `haptics`) with the
  minutes crossed and the ticks played. VoiceOver reads it as one adjustable
  element ("Reminder time", value "8:00 AM") that steps one minute, with four
  actions for an hour and ten minutes either way. Flows set a time with a slow
  swipe on it: 10 pt is one minute, dragging left goes later.
  `flows/settings-reminder-wheel.flow` sets 8:07 and a time across midnight
  and reads both back.
- `settings-method` — "Method" row opens `ProtocolEditor`
  (`Views/Settings/ProtocolEditor.swift`): a header with a close button
  (`#protocolEditorClose`), a method card (`#protocolEditorMethodCard`, "Your
  method", the method name, and a Switch button `#protocolEditorSwitch` that
  opens `MethodPickerSheet` with `methodPicker.pill|patch|ring` rows) over the
  onboarding schedule modules. Pill shows `TodayPillCard` (the pack card, its
  Change button and `PackTypeSheet`, then "Have you taken pill N yet?"); patch
  and ring show `RoutineDialCard` (`routineDialSegment.N`, `routineDial`,
  question or result row). It opens on today's position with the answer taken
  from the store, so the pinned Save (`#protocolEditorSave`) works without a
  tap. The line above Save (`#protocolEditorSaveNote`) says what saving clears;
  Save has no confirm alert.
- `settings-reminder-messages` — "Reminder messages" row opens
  `CustomReminderMessagesEditor` for Plus accounts: a mock Lock Screen with
  both reminders (`#reminder-preview-daily`, `#reminder-preview-followup`), a
  pencil per banner (`#reminder-edit-daily`) that opens
  `CustomReminderWordsEditor` (live banner, Title/Message card, X
  `#reminder-words-cancel`, checkmark `#reminder-words-done`, Reset
  `#reminder-words-reset`), a Tone control (`#reminder-tone-gentle` …) and
  pinned Save/Cancel; a free account gets a `PlusUpsellSheet` instead. `CustomReminderMessagesEditor.swift`.
- `settings-reminder-sound` - "Reminder sound" (`#settingsReminderSoundRow`,
  under Reminder messages; value is the first reminder's sound, "iPhone
  default", or "Shuffle") opens `ReminderSoundSheet`
  (`Views/Settings/ReminderSound/`) for Plus accounts; a free account gets a
  `PlusUpsellSheet`. Two tabs (`#reminderSoundTabFirst`,
  `#reminderSoundTabFollowUps`). First reminder: a Shuffle switch
  (`#reminderSoundShuffle`, "A new sound each day" or "N in the mix"), then
  iPhone default (`#reminderSound_system`) and 19 sounds in Calm, Nature,
  Cute and Funny (`#reminderSound_<file stem>`, e.g. `#reminderSound_kalimba`).
  A tap picks the sound and plays it; the round play button (VoiceOver "Play
  Kalimba") only plays. With Shuffle on, the rows become checkboxes for the
  mix, and the last one cannot be unchecked. Follow-ups: "Same as first
  reminder" (`#reminderSound_same_as_first`, naming that sound) over the same
  list. "Send me a test" (`#reminderSoundTest`) sends one notification 5 s out
  with the visible tab's sound (id `pillie_sound_test`, outside the managed
  reminder ids) and reads "Coming in 5 seconds…" meanwhile; with
  notifications off it reads "Turn on notifications". Each change saves and
  reschedules: pending reminders keep their ids and come back with the new
  sound (`soundName` in `userInfo`).
- `settings-reminder-sound-add` - "Add your own sound" in the same sheet. A
  coral card (`#reminderSoundAddCard`) tops both tabs and grows into the coral
  Add screen: a tile per source (`#reminderSoundSource_record`, `_video`,
  `_file`). Record (`#reminderSoundRecordButton`, a 0:30 timer and a live
  waveform) asks for the microphone; Video opens the Photos picker on videos;
  Audio file opens Files. A loading tile reads "Tap to cancel"; an import
  error shows as a line under the tiles (`#reminderSoundImportError`). "Pick
  the best part" has the waveform window, Listen (`#reminderSoundTrimListen`),
  four voices (`#reminderSoundEffect_normal|chipmunk|deep|echo`), a name
  (`#reminderSoundNameField`) and Save (`#reminderSoundSave`). Saving picks
  the sound on the tab you came from and lists it first in Your sounds
  (`#reminderSoundCustom_<index>`, "6 sec · from a file"), above Calm on both
  tabs. A long press offers Rename and Delete; Delete asks once, and a
  deleted sound leaves the settings (first reminder back to iPhone default).
  Files live in Library/Sounds, the index in Application
  Support/ReminderSounds. On a simulator, `/sound-draft` opens the trim
  screen on a bundled sound.
- `settings-reminder-sound-shared` - A sound file someone sent, opened in
  Pillie from Files, Messages or a share sheet (`public.audio`, Pillie is an
  Alternate handler). Onboarded with Plus: the Settings tab and the Reminder
  sound sheet open, a spinner (`#reminderSoundSharedPreparing`) reads the
  file through the real import, and "Pick the best part" opens headed "Sent
  to you" with the file's own name when it reads like one ("Owl voice memo"
  from `..Owl  voice..memo.caf`), otherwise "A friend's sound". Nothing is kept
  until Save; the row reads "<n> sec · sent to you". A file the import refuses
  shows "That sound didn't work" and the reason (`#reminderSoundImportError`)
  with Close. Without Plus the Reminder sound upsell opens; during onboarding
  the file is dropped. Pillie's copy of the file is deleted either way. On a
  simulator, `/sound-shared` sends one.
- `settings-reminder-sound-ask-friend` - The fourth tile on the Add screen,
  "Ask a friend" (`#reminderSoundSource_friend`, "They record it for you"),
  grows into a white screen: "Let them nag you", the message as the friend
  will see it with the invite link `idrisskone101.github.io/pillie/record`
  (`#reminderSoundFriendPreview`), a line saying the App Store page shows
  Pillie is a birth control reminder, three numbered steps, a line for
  Android friends, and "Send the link" (`#reminderSoundFriendSend`), a
  ShareLink with the message and `PillieAppStore.recordInviteURL`. That page
  (`docs/record.html`, built from the catalog by `make record-page`) has "Get
  Pillie" (App Store) and "Open the recorder" (`pillie://record`), plus a
  Smart App Banner whose app-argument is `pillie://record`. Nothing goes
  through a server: the friend records in recorder mode and sends the `.m4a`
  back, and the person opens it in Pillie (`settings-reminder-sound-shared`).
- `friend-recorder` - Recorder mode, the friend's side: a full-screen cover
  over everything, sheets included (`FriendRecorderPresenter` presents it
  from the top-most controller), from `pillie://record` or the welcome
  screen's "Recording a sound for a friend?". During onboarding, Close (intro
  or done screen) returns to the onboarding screen underneath, the welcome
  screen on a fresh install. Intro ("Record a sound for your friend",
  `#friendRecorderIntro`, `#friendRecorderStart`), then the same Record and
  "Pick the best part" screens with "Send it back" (`#reminderSoundSave`). It
  renders the take, encodes an AAC `.m4a` named after the sound, and opens
  the share sheet; when the sheet closes, "Sent? You're done."
  (`#friendRecorderDone`) with Record another (`#friendRecorderAgain`) and
  Close (`#friendRecorderClose`). Nothing is saved to the friend's library,
  every file it made is deleted, and onboarding does not move. No paywall,
  account, notification prompt or extra analytics. On a simulator,
  `/friend-recorder` opens it on the trim screen.
- `settings-supply-reminder` - "Supply reminder" ("5 days before", "1 patch
  left" for the patch, "Off" when switched off; hidden entirely for the ring
  method) pushes `SupplyReminderScreen` (ENG-271): a switch
  (`#supplyReminderToggle`, "Remind me to restock"), a stepper
  (`#supplyReminderThreshold`, "Before the pack ends", 3/5/7 days or 1/2
  patches, buttons labeled "Before the pack ends, 7 days") and a line
  (`#supplyReminderDate`) with the real date the reminder arrives: "With this
  pack, that is Wednesday, November 25." or "With your next pack, ..." once
  this pack's moment passed. The same line ends "It comes once per pack and
  doesn't repeat." The date comes from
  `ReminderSchedulePlanner.supplyReminderMoment`, the same function that plans
  the notification. Every change saves and reschedules at once; off hides the
  stepper and the line and plans no supply notification.
- `settings-smart-reminders` - a "Follow-up reminders" switch
  (`#settingsFollowUpToggle`) over "Follow up every" and "Repeat up to", which
  edit in place with minus and plus (`SettingsStepperRow`): ids
  `#settingsFollowUpInterval` and `#settingsFollowUpRepeats` (the adjustable
  label), with `.increase` / `.decrease` on the buttons. Each tap saves and
  reschedules. Off stores zero repeats and hides both steppers; "Repeat up
  to" starts at 1. A first launch starts at one follow-up after 30 minutes
  (`PillStore.FollowUpDefaults.calm`); an install from before that keeps 3
  every 10 minutes until it is changed. A free account sees "Plus" with a
  lock, and either row opens the follow-ups `PlusUpsellSheet`.
- `settings-cycle-day` - "Cycle day" row ("Day 17") opens, for the pill,
  `CycleDaySheet` (ENG-270): "Pill 17 of 28" (`#cycleDayTitle`) over one week
  of the pack as the Home blisters (`#cycleDayTile.N`, N = day in the pack),
  the picked pill ringed in ink with a tap badge and the weekday row
  relabeled so its column is today. Earlier pills show as taken. Swipe the
  week card (`#cycleDayWeek`) for another week; the dots (or "Week 3 of 14"
  past 12 weeks, `#cycleDayWeekIndicator`) follow. Save (`#cycleDaySave`)
  calls `store.updateCycleDay`; dragging the sheet down changes nothing.
  The patch and ring keep the old `CycleDayEditor` stepper (the board is
  pill only);
  the "Break-week notice" switch (`#settingsBreakNoticeToggle`) beside it is
  free for everyone (no lock).
- `settings-blocking` - the App blocking row (`#settingsAppBlockingRow`)
  opens the App blocking sheet (`BlockedAppsEditor.swift`, ENG-255) for
  Plus accounts; a free account gets a `PlusUpsellSheet`. The row is a plain
  row with the two-by-two grid icon and never shows app icons (feedback F10):
  with picks its value is the count ("4 apps and 2 categories"), or "Off" when
  blocking is switched off; with none it reads "No apps selected", on two lines
  when it is long (Japanese). The sheet's card shows the paused-app icon row
  (`PausedAppsRow.swift`: real icons from iOS, scaled past the tile edge so no
  backing shows around them; grey tiles on the simulator, or a stand-in icon
  with `picks=4,2&icon=20`). The sheet has one card and no Done
  button. With picks the card is dark while blocking is on
  (`#blockedAppsCardOn`, "4 apps and 2 categories wait for you" and the
  reminder time) and white while it is off (`#blockedAppsCardOff`); the
  switch on it (`#blockedAppsEnabledToggle`) saves on tap, and the Pick apps
  row under it (`#blockedAppsPickAppsRow`) opens Apple's picker, whose
  closing saves the picks. With nothing picked the card
  (`#blockedAppsNothingPicked`) holds Pick apps (`#blockedAppsPickApps`) and
  there is no switch. The screen asks for Screen Time itself. An install iOS
  has never asked reads a lead-in first (`#blockedAppsLeadIn`), and its
  Continue (`#blockedAppsLeadInContinue`) raises Apple's alert. When iOS
  refuses, it shows why (`#blockedAppsScreenTimeRefused`) and a Try again
  (`#blockedAppsTryAgain`). Home's blocking card, the Plus setup strip, and
  the update-trial announcement open the same sheet. `settings-app-blocking`
  covers every state, `blocking-lead-in` the lead-in from the first three
  with `/screen-time-unasked`, `blocking-screen-time-refused` the refusal
  with `/screen-time-refused`.
- `settings-subscription` — "Pillie Plus" row opens the system manage-
  subscriptions sheet for an active subscriber, or the honest paywall
  (`entry: .settingsSubscription`) for everyone else.
- `settings-language` — "Language" row (`#settingsLanguageRow`) pushes
  `LanguageScreen` (ENG-272): all 44 rows in one white card
  (`#languageRow.<code>`, `#languageRow.system` for Match iPhone), the
  current one bold with an ink check, scrolled into view on open. A tap
  switches the app language and the screen stays, already re-rendered in the
  new language.
- `settings-support` — "Share an idea" / "Report a problem" rows open a
  `mailto:` composer via `OpenLine`, with a copy-address fallback alert when
  no mail client is configured.
- `settings-garden` (ENG-299) - a Garden group
  sits between App blocking and More, also while the garden is locked
  without Plus, so anyone can hide the tab. "Waters itself"
  (`#settingsGardenWatersItselfToggle`, "A check-in waters the garden for
  you.") shows only while the garden is not frozen: on, a check-in waters
  the garden and the can leaves the tray and the Home card. "Show the garden"
  (`#settingsGardenShowToggle`, "Off hides it from Home and the tabs. Seeds
  keep adding up.") is on by default. Off freezes the garden
  (`GardenStore.setHidden`), drops the Garden tab and the Home card, and
  leaves the Settings pane where it was (`TabPaneContainer` removes only the
  Garden pane). Back on, the Garden wall's toast (`#gardenToast`) says "Just
  as you left it. 3 seeds were saved." the first time it is on screen, or
  "Just as you left it." when no seed came. Both are the person's switches,
  apart from the developer switch `GardenSwitch`.
- `settings-developer` (Debug builds only) — "Jump to a QA state" row
  (`#settingsDeveloperMenuRow`) opens the developer menu. See `features/developer-menu.md`.

## How to get to it (user POV)

- Tap the Settings tab.
- Scroll down: Supply reminder, App blocking, the Garden group, the More group (Pillie Plus,
  Language, Share an idea, Report a problem) and (debug) Developer sit below
  the first screen's fold.
- The time wheel, the two steppers and the break-week switch change in place. Any
  other row opens its editor sheet; each editor has its own Save/Done/Cancel,
  or (a few) no button at all - see Gotchas.

## Driving it with flows

- `flows/missed-dose-ways-in.flow` (ENG-322, board 3F, behind
  `MissedDoseSwitch`) - `#settingsMissedDoseRow` "Missed or late dose?" sits
  in More, directly above "Share an idea". Its sub-line reads "Where to
  check, for <country>" where the shipped table has a page for the resolved
  country and the method in use, else plain "Where to check". The row opens
  the page as "Your pill", "Your patch" or "Your ring", from below rather
  than growing out of a card, and it is gone with the switch off. The repo
  has no HELP group, so the row joins More rather than making one.
  `flows/missed-dose-after-answer-large-text.flow` shoots it at the largest
  text size.
- `flows/settings-editors.flow` - lands on Settings via `/plus-home` (so the
  Plus-gated rows show their real controls, not a `PlusUpsellSheet`), drags
  the time wheel twelve minutes later and back, steps both follow-up steppers up and
  down, flips the break-week switch off and on, then opens Reminder messages,
  Method, Cycle day, Supply reminder and App blocking in turn. Cycle day: tap
  pill 3, swipe a week, drag the sheet away, and the row still reads Day 1.
  Supply reminder (clock pinned to 1 Dec): the date line follows each stepper
  tap, the switch hides it, the close button and a drag down both
  return to Settings with the new value on the row.
- `flows/settings-large-text.flow` - Settings at AccessibilityL, top, middle
  and bottom. The two stepper rows stack with the icon in the rows' icon
  column and the stepper under the title.
  `flows/settings-large-text-garden-hidden.flow` is the same with the
  garden hidden (`pillie://debug/garden?hidden=1`): three
  tabs, and the Garden group with Show the garden off.
- `flows/settings-garden.flow` - Waters itself on a `garden?days=9` sample:
  on, the Garden tray has no `#gardenCan` and the Home card reads "Watered";
  off, the can is back. Then Show the garden on a new real garden
  (`switch=on&reset=1`, clock pinned): off leaves three tabs, no
  `#homeGardenCard`, and the switch still on screen (a tap lands only on
  screen, so the pane kept its place); a pill taken while hidden; on brings
  four tabs and the card back, and the Garden tab's toast reads "Just as you
  left it. 1 seed was saved." with "Seeds, 6".
- `flows/settings-follow-ups.flow` - a first launch shows the switch on, 30
  min and 1 time; the pending dump in `app.log` holds one follow-up. Off hides
  the steppers and leaves the 08:00 reminder alone; back on returns the count
  it had. Ends on the Supply reminder sheet, whose date line
  (`#supplyReminderDate`) says the reminder comes once per pack.
- `flows/settings-reminder-sound.flow` - on `/plus-home`, the row reads
  "iPhone default", the sheet opens on First reminder, Kalimba is picked,
  Follow-ups shows "Same as first reminder" naming Kalimba, Shuffle on reads
  "1 in the mix", and after the close button the row reads "Shuffle".
- `flows/settings-reminder-sound-frames.flow` - frames in the sheet with the frame watch
  on: the list scrolled, three sounds tapped, the tabs switched, the coral card grown into
  Add your own sound. Read it with `Pillie/scripts/frame-watch.py <flow folder>`.
- `flows/settings-reminder-sound-add.flow` - `/sound-draft?preset=sad_trombone`
  opens "Pick the best part"; Chipmunk and Save land the sound as
  `#reminderSoundCustom_0` ("Sound file", "from a file"), Follow-ups lists it,
  then the coral card opens the Add screen and the Record tile opens Record.
- `flows/settings-reminder-sound-shared.flow` - `/sound-shared?preset=owl`
  opens "Pick the best part" headed "Sent to you" with "Owl voice memo" in
  the name; Save lands it as `#reminderSoundCustom_0` ("sent to you"). Then
  `kind=text` shows `#reminderSoundImportError` with "That sound didn't
  work", and Close goes back to the picker. Last, `kind=m4a` opens the file
  recorder mode sends, named "Take your pill bestie".
- `flows/settings-reminder-sound-ask-friend.flow` - Back from a
  `/sound-draft` trim screen to the Add screen, then the Ask a friend tile
  opens "Let them nag you" with the preview and its invite link, the App
  Store line and `#reminderSoundFriendSend`.
- `flows/friend-recorder.flow` - `/friend-recorder?preset=honk` opens recorder
  mode on "Pick the best part"; "Send it back" opens the share sheet, which
  the flow sees through `#friendRecorderSharing` (labelled with the file
  name, present only while the sheet is up, since the system sheet is a
  remote view with no readable children). A tap on the dimmed cover above the
  medium sheet closes it, `#friendRecorderDone` shows, and Close returns to
  Today.
- `flows/invite-link-record.flow` - `pillie://record` on a fresh install
  opens recorder mode over the welcome screen, and Close (intro, then the
  done screen after a `/friend-recorder` take) returns to it. Then, onboarded
  with the Reminder sound sheet open on a `/sound-draft` trim screen,
  `pillie://record` opens recorder mode over the sheet, and Close returns to
  the sheet.
- `flows/settings-supply-reminder.flow` (ENG-271) — pins the clock on pill
  17 of 21 + 7, grants notifications, and dumps the pending requests to
  `app.log` three times: the `pillie_refill_reminder_` request fires on the
  date the screen prints (8 Dec at 5 days, 6 Dec at 7 days), and is gone
  once the switch is off.
- `flows/settings-cycle-day.flow` (ENG-270) — pins the clock, opens the
  Cycle day sheet on pill 17 of 21 + 7, taps pill 19 and saves (the row reads
  Day 19 and Home reads "Pill 19 of 28"), then opens it on a 24 + 4 sugar
  pill, a custom 30 + 5 no-pill break day, and a long 88 + 3 pack ("Week 6 of
  13", swiped to the next week), and finally the patch and ring stepper.
  Packs are set with `/pill-pack?active=&break=&kind=sugar|none&day=`.
- `flows/settings-cycle-day-rtl.flow` (ENG-270) — the same sheet in Arabic:
  the week reads right to left and a left-to-right swipe shows the next week.
- `flows/blocking-screen-time-refused.flow` — makes Screen Time refuse
  (`/screen-time-refused`), then opens the App blocking screen from the Home
  card, Settings, and the Plus setup strip. Each must show the refusal and
  Try again; Try again after `reason=none` lands on the working screen.
- `flows/blocking-lead-in.flow` — puts Screen Time back to never-asked
  (`/screen-time-unasked`), then opens the App blocking screen from the Home
  card, Settings, and the Plus setup strip. Each opens on the lead-in;
  Continue lands on the working screen, or on the refusal when
  `/screen-time-refused` is set.
- `flows/settings-app-blocking.flow` (ENG-255) — one shot per state on the
  board: nothing picked, on with apps and categories, on with apps, off,
  never asked, refused; the sheet from the Home card; Japanese (with the
  Settings row), German, and Arabic right to left. `/blocking-picks?picks=4,2`
  changes the stand-in picks under an open screen.
- `flows/type-fallback-latin-cjk-cyrillic.flow` and
  `flows/type-fallback-rtl-indic-thai.flow` (ENG-250) — Home, History,
  Settings and the App blocking screen in 13 languages (en, de, ja, zh-Hans,
  ko, ru, el; ar, ur, hi, bn, ta, th). Run them after touching `Font.pillie`,
  `ScriptFontCascade` or `pillieTracking`: non-Latin text draws in Apple's
  rounded system font behind Allo, digits stay in Allo, and Arabic, Urdu,
  Indic and Thai lose letter spacing. Give each its own locked run.
- `flows/perf-script-fallback.flow` (ENG-250) — `perf.flow` in Russian, where
  every Allo call site goes through `ScriptFontCascade`. Compare its
  `frames.json` and `perf-launch.json` with `perf.flow` on the same build.
- `flows/settings-reminder-messages.flow` — opens Reminder messages on the
  default copy, switches tone to Direct then Gentle (both banners change),
  then in the pencil's edit sheet blanks the daily title and cancels with X
  (Gentle stays), blanks it again and taps Reset (the Gentle title returns),
  blanks it once more and keeps it with the checkmark so the line reads
  "Your own words.", saves, and reopens the row to find "Your own words."
- `flows/settings-schedule.flow` — opens Method on a pill account, taps a
  pill, swaps the pack through the Change sheet, opens the method picker,
  closes it on the current method, switches to Patch and Ring through it, saves the ring, then reopens on an established patch
  routine (day 10) to prove the dial seeds on patch 2, and closes with ✕.
- `flows/settings-language.flow` — opens the Language row, switches to
  German (the screen stays and its title becomes "Sprache", the tab bar
  "Einstellungen"), then Arabic, then English, scrolls to the end of the list
  and goes back.
- `flows/notifications-app-language.flow` — on an English simulator, grants
  notifications, dumps the pending reminders to `app.log`, picks Deutsch in
  the Language row, and dumps again. Every pending reminder keeps its
  identifier and comes back with German words.
- `flows/notifications-new-ring.flow` — grants notifications, seeds a ring
  on day 25 and dumps the pending reminders, then moves the clock to day 30
  with the new ring never logged and dumps again. Both dumps hold the day 29
  new ring reminder (first one only) and one "Insert your ring" nudge a day
  for the next three days, and no removal reminder or break notice after.
- `flows/notifications-winback.flow` (ENG-173) — grants notifications,
  starts a hard-paywall trial at day 13 with reminders only, and dumps the
  pending requests: day 10 and day 13 trial notices, no day 15 notice, and the
  `pillie_winback_slot1/2/4_*` pushes (slot 3 is retired). Then the same on a blocker trial in German.
- Not driven by a flow, and why:
  - `settings-subscription`'s paywall branch (free/trial accounts) is the
    same `HonestPaywallBoard.settingsFree` covered by
    `flows/paywall-boards.flow` (`board=settingsFree`); this file's flow
    doesn't re-open it from the Pillie Plus row too.
  - `settings-subscription`'s manage-subscription branch (an active
    subscriber) opens `.manageSubscriptionsSheet`, a system StoreKit sheet
    with no accessibility identifiers Pillie owns, that also needs a real
    completed sandbox purchase to reach — not reachable from a debug deep
    link, so not scripted.
  - `settings-support`'s mailto rows hand off to Mail.app or the system
    "no mail account" alert, outside Pillie's own ax tree.
  - `settings-reminder-messages` / `settings-smart-reminders` /
    `settings-blocking`'s free-account `PlusUpsellSheet` branch is covered by
    `features/paywalls.md`'s paywalls doc, not repeated here.
  - `settings-developer` is covered by `flows/developer-menu.flow`.

## Gotchas

- `ProtocolEditor` presents at `.presentationDetents([.large])` and closes
  without saving through its ✕ button (`#protocolEditorClose`).
  `CustomReminderMessagesEditor` is also `.large` and has an explicit "Cancel"
  button (`global.action.cancel` -> "Cancel").
- `CycleDaySheet` (and the patch and ring `CycleDayEditor`) present at a
  partial `.height(N)` detent with no Cancel or Close button: dismiss by
  dragging it down or tapping the dimmed area above it.
- Language is pushed, not a sheet: leave it with
  `tap --id settingsSubScreenBack` (or a left-edge swipe). Supply reminder
  and App blocking are sheets: `tap --id settingsSubScreenClose` or drag down.
- `BlockedAppsEditor`'s "Done" button (`global.action.done` -> "Done") calls
  `saveSelectionAndReconcile` even with an empty selection — prefer the
  scrim-tap dismiss above if you only want to look at it.
- The Reminder messages / Follow up every / Repeat up to / App blocking rows render a
  `PlusUpsellSheet` instead of their real editor whenever
  `SubscriptionManager.shared.hasPlusAccess` is false — land on `/plus-home`
  first if you want the editor, not the upsell.
- The whole `#settingsDeveloperMenuRow` section only exists behind
  `#if DEBUG` — it is not in a release build.
- The supply row's value and options switch on `store.pack.method`: days
  before for the pill, patches left for the patch, and the row is missing
  entirely for the ring. Match whichever method the deep link you used
  seeded, not the `.qa-artifacts/flows/smoke/03-settings.ax.txt` outline's
  pill-method labels by default.
- Row and section labels are localized (`PillieLocalization.string`, default
  table `Localizable.xcstrings`); match the dump for the active language, not
  the English text in this file, once you've changed `?lang=`.
