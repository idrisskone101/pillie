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

- `settings-open` selects the Settings tab; title `settings.navigation.title`
  -> "Settings".
- `settings-reminder-time` - the coral card (`#settingsReminderRuler`,
  `Views/Settings/ReminderTimeRuler.swift`). No thumb: a horizontal drag moves
  the ruler under a fixed pointer, one tick per 10 minutes, 11.25 pt apart, and
  the time saves once on release (`saveSettingsReminderTime`). VoiceOver reads
  it as one adjustable element ("Reminder time", value "8:00 AM") that steps
  five minutes. Flows set a time with a slow swipe on it: 67.5 pt is one hour,
  dragging left goes later.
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
- `settings-supply-reminder` - "Supply reminder" ("5 days before", or "1 patch
  left" for the patch; hidden entirely for the ring method) opens
  `RefillReminderThresholdEditor`.
- `settings-smart-reminders` - "Follow up every" and "Repeat up to" edit in
  place with minus and plus (`SettingsStepperRow`): ids
  `#settingsFollowUpInterval` and `#settingsFollowUpRepeats` (the adjustable
  label), with `.increase` / `.decrease` on the buttons. Each tap saves and
  reschedules. A free account sees "Plus" with a lock, and either row opens
  the follow-ups `PlusUpsellSheet`.
- `settings-cycle-day` - "Cycle day" row ("Day 17") opens `CycleDayEditor`;
  the "Break-week notice" switch (`#settingsBreakNoticeToggle`) beside it is
  free for everyone (no lock).
- `settings-blocking` - the App blocking card (`#settingsAppBlockingRow`)
  opens `BlockedAppsEditor` for Plus accounts (status toggle +
  FamilyActivityPicker); a free account gets a `PlusUpsellSheet`. With picks
  it shows the paused-app icon row (`PausedAppsRow.swift`: real icons from
  iOS, grey tiles on the simulator) over "4 apps and 2 categories" and "wait
  until you check in"; with none it reads "No apps selected". `BlockedAppsEditor.swift`.
  The editor asks for Screen Time itself. An install iOS has never asked
  reads a lead-in first (`#blockedAppsLeadIn`), and its Continue
  (`#blockedAppsLeadInContinue`) raises Apple's alert. When iOS refuses, it
  shows why (`#blockedAppsScreenTimeRefused`) and a Try again
  (`#blockedAppsTryAgain`) instead of the toggle and Choose apps. Home's
  blocking card, the Plus setup strip, and the update-trial announcement open
  the same editor. `blocking-lead-in` drives the first three with
  `/screen-time-unasked`, `blocking-screen-time-refused` with
  `/screen-time-refused`.
- `settings-subscription` — "Pillie Plus" row opens the system manage-
  subscriptions sheet for an active subscriber, or the honest paywall
  (`entry: .settingsSubscription`) for everyone else.
- `settings-language` — "Language" row (`#settingsLanguageRow`) opens
  `LanguagePickerSheet`.
- `settings-support` — "Share an idea" / "Report a problem" rows open a
  `mailto:` composer via `OpenLine`, with a copy-address fallback alert when
  no mail client is configured.
- `settings-developer` (Debug builds only) — "Jump to a QA state" row
  (`#settingsDeveloperMenuRow`) opens the developer menu. See `features/developer-menu.md`.

## How to get to it (user POV)

- Tap the Settings tab.
- Scroll down: Supply reminder, App blocking, the More group (Pillie Plus,
  Language, Share an idea, Report a problem) and (debug) Developer sit below
  the first screen's fold.
- The ruler, the two steppers and the break-week switch change in place. Any
  other row opens its editor sheet; each editor has its own Save/Done/Cancel,
  or (a few) no button at all - see Gotchas.

## Driving it with flows

- `flows/settings-editors.flow` - lands on Settings via `/plus-home` (so the
  Plus-gated rows show their real controls, not a `PlusUpsellSheet`), drags
  the ruler two hours later and back, steps both follow-up steppers up and
  down, flips the break-week switch off and on, then opens Reminder messages,
  Method, Cycle day, Supply reminder and App blocking in turn, shooting each
  open sheet and closing it without saving.
- `flows/blocking-screen-time-refused.flow` — makes Screen Time refuse
  (`/screen-time-refused`), then opens the blocked-apps editor from the Home
  card, Settings, and the Plus setup strip. Each must show the refusal and
  Try again; Try again after `reason=none`
  lands on the working editor.
- `flows/blocking-lead-in.flow` — puts Screen Time back to never-asked
  (`/screen-time-unasked`), then opens the blocked-apps editor from the Home
  card, Settings, and the Plus setup strip. Each opens on the lead-in;
  Continue lands on the working editor, or on the refusal when
  `/screen-time-refused` is set.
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
  German, proves German strings appear (nav title "Einstellungen", sheet
  header "Sprache"), then switches back to English.
- `flows/notifications-app-language.flow` — on an English simulator, grants
  notifications, dumps the pending reminders to `app.log`, picks Deutsch in
  the Language row, and dumps again. Every pending reminder keeps its
  identifier and comes back with German words.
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
- `RefillReminderThresholdEditor` and `CycleDayEditor` present at a partial `.height(N)` detent with no Cancel or
  Close button and no `.interactiveDismissDisabled()` — dismiss by tapping
  the dimmed area above the sheet, not by hunting for a label that isn't
  there.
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
