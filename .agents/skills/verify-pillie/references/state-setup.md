# Reaching a state without clicking through

Debug builds only. `make qa` / `make ns-mac-qa` build Debug, so all of this works on the simulator.

## Debug deep links

In a flow: `openurl pillie://debug/<path>?lang=en`. The runner accepts the iOS "Open in Pillie?" alert. Add `?lang=<code>` (any `AppLanguage` raw value, e.g. `de`, `it`, `ar`) to set the app language in the same step. Source: `Pillie/Pillie/PillieApp.swift` `handleDebugDeepLink`.

| Path | Lands on |
| --- | --- |
| `/plus-home` | Home, onboarding complete, Plus on. The default starting point. |
| `/plus-app-blocking-setup?stage=reminder\|paused\|shake\|ask\|refused\|picks&selected=N&reason=cancelled\|conflict&featured=tiktok\|instagram\|youtube\|messages&access=notAsked&terms=hard&expired=0\|1` | The onboarding app-blocking step on any stage of the rehearsal. No `stage` opens the ask. `selected=N` opens the picks with a stand-in selection of N. `stage=refused` also makes "Try again" fail the same way (clear it with `/screen-time-refused?reason=none`). `access=notAsked` draws the stage as before Apple's Screen Time prompt, which the always-allowed simulator cannot otherwise show. `terms=hard` drops the entitlement so the trial line shows, and with `expired=1` it shows the locked screen. |
| `?stage=…` | Any debug link that lands on the app-blocking step: open the rehearsal on that stage, as above. |
| `/screen-time-refused?reason=conflict\|cancelled\|none` | Screen Time authorization fails for this launch the way a real iPhone refuses it: `conflict` (default) is another app holding access, `cancelled` is any other refusal, `none` lets the next request succeed |
| `/blocking-picks?picks=4,2` | Nothing but `picks`: 4 stand-in apps and 2 categories (`picks=4`, apps only; `picks=0`, none) under whatever screen is open. `picks=` works on any debug link. Add `icon=20` and the App blocking card draws a stand-in app icon 20 pt wide inside iOS's 32 pt token label, to check that the tile is filled (the simulator draws no real icons). |
| `/screen-time-unasked` | Screen Time reads as never asked until the next request, so the blocked-apps editor opens on its lead-in. The request then approves, or refuses per `/screen-time-refused` |
| `/onboarding-question?step=missFrequency\|painPoints\|missFeeling\|goal\|method\|riskWindow\|acquisitionSource` | Onboarding on that step (any `OnboardingFlow.Step` case name), in the running app. A relaunch on `riskWindow` or `acquisitionSource` with no today pick resumes on `method`. |
| `/trial-grant` | A fresh reverse trial starting now |
| `/trial-age?days=N` | The current trial aged back N days |
| `/trial-eve-of-break` / `/trial-break-week` | Trial on the eve of, or during, the break week. Under the calendar-day rule the days keep counting through the break; add `trialDays=active` to see an older install's frozen badge. |
| `/trial-activation-hub?state=unconfigured\|partial\|full&terms=hard` | A fresh trial with Plus setup at 1/3 (`unconfigured`: reminders only), 2/3 (`partial`: plus blocking), or 3/3 (`full`: plus custom messages, strip hidden). Clears `plusSetupFinished` so the Today setup strip comes back. |
| `?trialDays=active\|calendar` | Any debug link: switch the install's ENG-242 trial day rule before the link runs. The next grant follows it. |
| `?paywallConcept=control\|reviews\|garden\|price_by_day\|lifetime\|none` | Any debug link: before the link runs, pin the paywall_concept_v1 flag value for every paywall opened after it. Only hard-terms boards change. `garden` needs a living plant (`/garden?days=9&plus=off`) and `lifetime` a price (`/paywall-lifetime`), or they show control. The pin survives a relaunch; `none` drops it so the `paywall-concept` flag decides. |
| `?trialLength=seven_days\|control\|none` | Any debug link: after the link runs, pin the trial_length_v1 flag value (`seven_days` is 7 days, `control` 14) and set a running trial's stored length to the result. Only a calendar-day install enrolls, so pair it with `trialDays=calendar` on a simulator that has older state. The onboarding grant takes the pin and logs the exposure; `none` drops it so the `trial-length` flag decides. |
| `/trial-clear` | No trial grant, one-shot flags and `plusSetupFinished` cleared |
| `/trial-end-paywall?terms=soft&cohort=blocker&success=1&subscriber=1` | Home with an expired trial, and the trial-end paywall presents without a relaunch (a relaunch drops the expired clock). Default is the hard wall; `terms=soft` is the closable pre-cutover wall with "Continue with free reminders". Same states as the developer menu's `trialExpired*` rows. |
| `/early-gift?day=0\|10\|27\|30\|31&code=1\|0&claimed=1\|0&grant=1\|0` | An onboarded, non-paying pre-cutover install on that day of its early gift (ADR 0008, 2026-12-08), offer flag cleared so the gift screen shows again. Day 31 is the wall. `code=0` is an offering without `early_gift_code`: no gift starts. `claimed=1` turns Plus on 8 seconds later, as a redeemed code would. `grant=0` drops the old trial grant. `/trial-clear` removes the gift. Debug builds ignore the live offering's `early_gift_code` and take the code only from this link. |
| `/paywall-lifetime?price=%2489.99\|clear` | The honest paywall shows a Lifetime tile at that price, because the RevenueCat Test Store offering has none. Stored in defaults, so it survives relaunch until `price=clear`. Display only: no package backs it. |
| `/trial-end-extend?arm=default\|v2\|none&trigger=cancel\|restore\|none&notifications=on\|off&clear=1` | The hard trial-end wall, risen straight into the one-time extend offer (ENG-172) as after a cancelled Apple sheet or an empty restore. `arm` serves that price-test arm's `extend` package (`default` annual.extend $29.99, `v2` annual.extend.v2 $39.99) and sticks across launches; `none` reads the real Test Store offering, which has no `extend` package, so no card (ENG-325). `notifications` overrides the reminder row until relaunch; `clear=1` resets the once-per-device Keychain phase; `trigger=none` raises nothing, so a cancelled purchase (with `/purchase-outcome?result=cancelled`) or a real Restore (with `/restore-outcome?result=none`) raises the card. |
| `/purchase-outcome?result=cancelled\|trial\|clear` | `purchase(_:)` ends this way without RevenueCat and logs `Pillie QA purchase product=… offering=…` (ENG-325): `cancelled` is Apple's sheet closed, `trial` a free-trial purchase that turns Plus on, `clear` goes back to RevenueCat. Lasts until relaunch. |
| `/plan-end?days=N&tap=warning` | A paid plan that ends N days from now (default 0). N > 0 is a Plus subscriber who turned renewal off, with the warning and end-day note queued; N ≤ 0 is the hard wall after the plan ended ("Your Pillie Plus has ended."). `tap=warning` acts as a tap on the warning push: Settings opens Apple's subscription sheet. Lasts until relaunch; `/trial-clear` removes it. |
| `/winback-open?slot=1\|2\|4&variant=reminder` | Acts as a tap on that win-back push (ENG-173): logs `winback_notification_opened` and shows the trial-end wall with `source=winback`. It never raises the extend offer; `slot=3` is retired and refused. `variant` (`reminder`, `blocker`, `not_a_reminder`, `days`, `new`) defaults to the reminder-only copy for that slot. |
| `/restore-outcome?result=error\|none\|restored\|clear` | Restore Purchases returns that outcome without calling RevenueCat: `error` is a network failure (`error_category=network`), `none` finds no active purchase, `restored` also turns Plus on, `clear` goes back to real RevenueCat. Lasts until relaunch. |
| `/honest-paywall?board=duringTrial\|settingsFree\|trialEndedReturningHard\|trialEndedReturningLegacy` | One paywall board |
| `/update-trial-announcement` | Onboarded free user; the next launch shows the trial announcement |
| `/whats-new?version=3.0\|off&seen=clear\|<v>&release=<name>&button=done` | What's New: run as that app version (relaunch), set the last seen version, or put a panel up now (`launch`, `two`, `single-notes`, `single`, `notes`, `five`, `six`, `plus`). See `features/whats-new.md`. |
| `/review-ask?streak=N&plus=1&asked=early_streak:13,first_seed:3&thanked=1` | Arms the review ask in a Debug build until relaunch and rewrites its ledger: which moments asked how many days ago, and whether the gift's thank-you closed. `streak=N` also lands on Home as an onboarded pill user with N days taken and today due (free unless `plus=1`). The invisible `#reviewAskDebug` marker names what the last calm moment did. See `features/today.md`. |
| `/intervention-seed?count=N` | N fake shield intercepts (the shield itself never shows on a simulator) |
| `/routine-day?method=patch\|ring&day=N` | Onboarded Plus user on a fresh 21 + 7 patch or ring routine at cycle day N (1 to 28), earlier tasks logged, no start-day grace. Pair with `/fixed-now` to cross days. |
| `/pill-pack?active=N&break=N&kind=sugar\|none&day=N` | Onboarded Plus pill user on any pill pack (a preset when it matches one, else custom), at cycle day `day` with earlier days backfilled as taken. `kind=none` makes the break pill-free. Pair with `/fixed-now` for stable dates. |
| `/missed-dose/pill?log=TTTTTTTMM&active=21&break=7&kind=none` | Onboarded Plus pill user with `MissedDoseSwitch` on, whose pack started `log.count` days ago; today is the day after the log and not yet taken. One letter per day from pill 1: `T` checked in on time, `M` nothing logged, `X` nothing logged and answered "Missed it" (ENG-322, so that pill is hollow and a tap opens the page rather than asking again). `kind=none` makes the break a week with no pills. See `features/today.md`. |
| `/missed-dose?switch=on\|off` | Turns `MissedDoseSwitch` on or off and nothing else. The switch is read when a card draws, so `launch` after turning it off. A flow that turns it on ends by turning it off. |
| `/history-state?state=board\|midpack\|afterbreak\|dayone` | Onboarded Plus pill user with a History seeded like the ENG-260 / ENG-256 boards. `board`: pack from 16 days ago, pills 4 and 10 missed. `midpack`: 8 pills backfilled before Pillie (pale green). `afterbreak`: a finished pack with a passed break and pill 1 of the next pack today. `dayone`: a pack starting today. Pin `/fixed-now?at=2026-11-17T15:00:00Z` (`afterbreak`: `2026-11-29T15:00:00Z`) first to match the boards. |
| `/history-fold?p=<0...1>&rm=<0\|1>` | `p` holds the History fold at a progress with no animation: 0 is the open month, 1 the folded week, anything between is a frame of the pull (ENG-269). `rm=1` makes the fold and the month paging behave as with Reduce Motion (no tracking, a cross-fade), `rm=0` undoes it. Open History first. |
| `/sound-draft?preset=<PresetSound raw value>` | Plus on, the Settings tab, and the Reminder sound sheet open on "Pick the best part" with that bundled sound (e.g. `sad_trombone`) prepared through the real `SoundImport.prepare`, as a file source. The simulator has no microphone and its Photos and Files pickers are hard to drive, so this is how a flow reaches the trim screen. Back leads to the coral Add screen. Run `/plus-home` first so onboarding is complete. |
| `/sound-shared?preset=<PresetSound raw value>&kind=<audio\|text>` | Plus on, then a sound file someone sent, opened in Pillie: the bundled sound (default `owl`) copied to `tmp/IncomingDebug/..Owl  voice..memo.caf` goes through the same router as a real file (`IncomingLink`), so the Settings tab and the Reminder sound sheet open on "Pick the best part" with "Owl voice memo" as the name. `kind=text` sends a text file named `Voice memo.m4a`, which the import refuses with `#reminderSoundImportError`. Run `/plus-home` first so onboarding is complete; during onboarding the file is dropped. |
| `/garden?log=TTMR&days=N&missed=M&rest=K&water=poured&seeds=S&shelves=K&full=1&itself=1&hidden=1&plus=off` | Opens the Garden tab on a garden lived through the real rules from a log pattern (`log`, or `days` on track, default 9, then `missed`, then `rest`; the last day is today), then the adjustments. It stops following the streak until relaunch. The garden switch is on in every build. `switch=off` turns it off (three tabs, Debug only) and does nothing else, and a flow that uses it ends with `switch=on`; `switch=on&reset=1` starts a new garden that follows the log. Every named state is a row in `features/garden.md`. |
| `/garden-action?pot=N&do=water\|trim\|remove\|plant_here\|plant\|step_closer` | Does to pot N what its VoiceOver action does, if the pot offers it now (`GardenPotAction.offered`). Opens the Garden tab. See `features/garden.md`. |
| `/plants?plant=tomato&stage=4&dry=2` | The plant gallery: one plant (`daisy` or `tomato`) on a pot at a stage (0 to 4) and condition (`dry` 0 to 4). Works with the garden switch off. See `features/garden.md`. |
| `/countdown-card` | Gallery of the 16 patch and ring countdown card states |
| `/fixed-now?at=<epoch\|ISO8601\|off>` | Pins the app clock. Use it to make calendar ids and "due" state deterministic. |
| `/request-notification-permission` | The system notification prompt |
| `/notification-complete` | Runs the reminder's Complete action for today (`NotificationManager.completeReminder`), as if tapped while the app is open |
| `/dump-pending-notifications` | Pending local notifications written to OSLog (pair with `log start` / `log stop`) |
| `/posthog-smoke` / `/error-tracking-smoke` | Analytics and error-tracking smoke events |

## Developer menu scenarios

Home `#developerMenuAvatarButton`, or Settings `#settingsDeveloperMenuRow`, opens the menu. Each row is `#developerScenario.<name>`. Source: `Pillie/Pillie/Services/DebugQA.swift`.

- Pack: `missedRecentDays`, `packComplete`, `marketingCalendar`
- Trial, new user: `trialActive`, `trialEveOfBreak`, `trialMidBreak`, `trialLastDay`, `trialExpiredNewUserBlocker`, `trialExpiredNewUserReminder`, `trialExpiredNewUserSuccess`, `trialExpiredNewUserRollback`, `trialExpiredNewUserReturning`
- Trial, grandfathered: `trialExpiredGrandfatherBlocker`, `trialExpiredGrandfatherReminder`, `trialExpiredGrandfatherReturning`
- Other: `plusSubscriber`, `existingUserTrialAnnouncement`, `reviewAsk`, `clearTrial`

## Defaults before launch

`defaults KEY TYPE VALUE` then `launch`. Keys: `onboardingStep` (raw `OnboardingFlow.Step` int, `Services/OnboardingFlow.swift`), `pillie.appLanguage` (an `AppLanguage` raw value), `trialInstallHardPaywallCohort` (`pre_cutover` or `post_cutover`), `homeBlockingStatusCardDismissed`, `plusSetupFinished` (bool; `true` hides the Today Plus setup strip).

## Fresh install

`fresh` then `launch` gives first-launch onboarding (Welcome, `#protectionPlanPrimaryCTA` "Get started").

## Not reachable on a simulator

- Real FamilyControls app picking and the shield UI. Authorization reports approved on a simulator (`AppBlockingManager.swift`). Use `/trial-activation-hub`, `selected=N`, and `/intervention-seed` instead.
- DeviceActivity schedules. `PillieDeviceActivityMonitor` never fires on a simulator.
- Real purchases. The scheme uses `Configuration.storekit`. Never tap a purchase CTA in a flow.
- Shake. Tap `#shakeConfirmStage` once per shake, or `#shakeTapToConfirmFallback` to finish at once.
- Remote push. The app only schedules local notifications.
