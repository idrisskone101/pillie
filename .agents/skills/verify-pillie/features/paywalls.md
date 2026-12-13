# Paywalls

Every paid-access surface funnels into `HonestPaywallHost` ->
`HonestPaywallScreen`, which renders one of a small set of "boards" from
`HonestPaywallBoard`. A separate, transient `commerceAccessVerification`
screen can appear while the app resolves RevenueCat/trial access. Copy and
CTAs change often; this file names the mechanism, not the wording.
`Views/Paywall/*.swift`, `Services/Paywall/*.swift`.

## Sub-features

In the `control` arm of `paywall-design-experiment` below, every board
shares one layout (S3, Oct 2026): a pink backdrop with a
decorative iPhone showing the app-blocking shield (`PaywallPhoneMockup.swift`;
its clock is the user's reminder time), and a cream sheet over it with the
board's title, subtitle, plan cards, one 5-star App Store review quote, the
CTA, a reassurance line, and Restore · Terms · Privacy. The board is a
`HonestPaywallMoment` plus a `HonestPaywallStory` (title, subtitle, review).

- `paywall-during-trial` (moment `duringTrial`) — "Keep Plus after your
  trial ends." with the live day count, or the ends-tonight line on
  the last day. Under the CTA: "You’re charged today. Cancel anytime in
  Settings." Reached from Home's trial chip (`entry: .trialStatus`) or debug
  `board=duringTrial`. Dismissible (Close).
- `paywall-settings-free` (moment `settingsFree`) — Get Plus: "Lock your
  apps until you take your pill." (patch and ring get their own title).
  Reached from Settings' "Pillie Plus" row or a `PlusUpsellSheet`'s
  "Get Pillie Plus" CTA. Dismissible (Close).
- `paywall-trial-ended` (moment `trialEnded(terms)`) — shown once a trial has
  expired:
  - hard (post-cutover): "Get your reminders and app blocking back."
    **Not dismissible**: no Close, purchase/restore is the only way out.
    Debug `board=trialEndedReturningHard`.
  - legacy (grandfathered, who keep free daily reminders): the Get Plus story
    with the Keep verb, Close, and "Continue with free reminders". Debug
    `board=trialEndedReturningLegacy`.
  `HonestPaywallStoryFactory.swift`, `HonestPaywallBoard.swift`
  (`HonestPaywallMoment.chrome`).
- `paywall-design-experiment` (paywall_design_v1) — PostHog flag
  `paywall-design` picks the honest paywall's look per install: `control` is
  the S3 layout above, `classic` is the paywall main had before PR #383
  (2c8062a): title and subtitle over coral chips, stat tiles or Free / Plus
  cards, three stacked plan tiles, and a footer with Restore purchases plus
  Terms and Privacy. Only the content view differs
  (`HonestPaywallLayout`, `Classic*.swift`); purchase, restore, the extend
  offer, success and telemetry are shared. The arm is stored on first view
  (`paywall_design_v1_arm`); with no flag the install sees S3 and stays
  unenrolled. Each view of an enrolled install sends `$feature_flag_called`.
  Debug: `design=classic|control|none` on `/honest-paywall` pins or forgets
  the arm. `Services/Experiments/PaywallDesignExperiment.swift`.
- `paywall-plus-upsell` — the compact `PlusUpsellSheet` (not a
  `HonestPaywallBoard`) opened from a locked Settings row
  (Reminder messages / Interval & Repeats / Your apps) on a free account.
  Its own "Get Pillie Plus" opens the full paywall
  (`entry: paywallSurface.paywallEntry`); "Not now" just dismisses; "Restore"
  runs a restore with the same alerts as the honest paywall.
  `Views/Components/PlusUpsellSheet.swift`.
- `paywall-restore` (ENG-74) — Restore on any honest paywall or the upsell
  sheet ends in one `RestoreOutcome`: restored (the paywall plays the success
  screen, Plus on; the upsell sheet just dismisses),
  no active purchase ("No subscription found" with Contact support and OK),
  or failed ("Couldn’t restore your purchases" with Try again, Contact support,
  and Not now). Contact support opens the "Pillie — Restore Purchases" Open
  Line mail, or the copy-address fallback when Mail can't open. Analytics:
  `restore_succeeded`, `restore_completed` with `reason`, `restore_failed`
  with `error_category`, all with `surface`. `Views/Paywall/PaywallAlert.swift`,
  `Services/RestoreOutcome.swift`.
- `paywall-checkout-stack` (ENG-155) — three side-by-side plan cards: Month
  (`#paywallTile.monthly`), Year (`#paywallTile.annual`, selected by default,
  with the SAVE badge and per-month price), and Lifetime
  (`#paywallTile.lifetime`) only when `PaywallOfferingsSnapshot.sellsLifetime`
  is on and the offering exposes a lifetime package. It is off since Nov 2026,
  so both designs sell Year and Month only; `pillie://debug/paywall-lifetime`
  still forces the tile for QA. The selected card is what the CTA buys and fires
  `paywall_plan_selected` with its `plan`. The reassurance
  (`#paywallReassurance`) is plain text: "Cancel anytime in Settings", the
  in-trial "You’re charged today…" line, or "One payment. No renewal." for
  Lifetime. The footer's "Restore" (`#paywallRestoreButton`, a11y label
  "Restore purchases") is the only control that restores; Terms
  (`#paywallTermsLink`) and Privacy (`#paywallPrivacyLink`) open the GitHub
  Pages legal docs. On S3 the purchase button (`#paywallPurchaseButton`),
  continue-free, reassurance and footer are pinned to the bottom edge, and the
  phone hero gives up height (down to 190 pt) so the story fits above them;
  longer copy scrolls under the pinned checkout, so Restore is tappable at
  rest. Close (`#paywallClose`) is pinned outside the scroll in both designs.
  `Services/Paywall/PaywallCheckoutBuilder.swift`,
  `Views/Paywall/HonestPaywallView.swift`.
- `paywall-success` (ENG-172, Paper S2c) — every honest-paywall purchase and
  restore, the extend offer included, ends on one screen: the plans drop, the
  phone's shield flips to "Plus is on" with a check badge and one `.success`
  haptic, then a sheet rises with the title ("…on again." after a trial or a
  restore), the plan chip, the four Plus perks, the next reminder (left out
  when notifications are denied), the button ("Done" from Settings, else
  "Back to today") and the manage line (renewing plans only). Settled at
  1.14 s; Reduce Motion is two fades settled at 0.45 s. `HonestPaywallHost`
  keeps the board it opened on, so Plus turning on does not drop the screen.
  `Services/Paywall/PaywallSuccess.swift`, `Views/Paywall/PaywallSuccessSheet.swift`,
  `Views/Paywall/PaywallPhoneMockup.swift`.
- `early-gift` (ADR 0008, 2026-12-08) — not a paywall board. A pre-cutover
  install with no Plus and no trial, when the RevenueCat offering metadata
  has `early_gift_code`, is gifted lifetime Pillie Plus. The gift screen
  (`#earlyGift`): coral gradient, a gift tile, a ticket card
  (`#earlyGiftTicket`), three rows, "Claim my gift" (`#earlyGiftClaim`) and
  Later (`#earlyGiftLater`). It shows once over Home before What's New, and
  the Home strip slot row (`#homeEarlyGiftStrip`, Open `#homeEarlyGiftOpen`)
  reopens it for 30 days. From day 31 it replaces the root without Later,
  with Restore purchases (`#earlyGiftRestore`). Claim opens Apple's offer
  code redemption, so never tap it on the simulator: `claimed=1` on the
  debug link turns Plus on instead, and the thank-you (`#earlyGiftThanks`,
  done `#earlyGiftThanksDone`) follows. `#earlyGiftTypedCode` shows the code
  only when the redemption URL did not open. `Services/EarlyGift/*.swift`,
  `Views/EarlyGift/*.swift`, `Views/Home/EarlyGiftStrip.swift`.
- `paywall-commerce-access-verification` — a transient full-screen loading
  gate (`#commerceAccessVerification`) shown (a) at the app root right after
  onboarding, before `MainTabView`, while RevenueCat resolves, and (b) inside
  onboarding's app-blocking step, while trial activation resolves. On
  failure it shows `#commerceAccessRetryButton` and
  `#commerceAccessRestoreButton`. `ContentView.swift:363-372,616-624,878-951`.

## How to get to it (user POV)

- Settings > "Pillie Plus" row, on a trial or free account: opens the honest
  paywall.
- Settings > a locked Plus row (Reminder messages / Interval / Repeats /
  Your apps) on a free account: opens the compact upsell sheet first; its
  "Get Pillie Plus" button opens the full paywall.
- Home's trial chip, while a Reverse Trial is active: opens the "keep it"
  board directly.
- Debug-only, no clicking through: `pillie://debug/honest-paywall?board=
  duringTrial|settingsFree|trialEndedReturningHard|trialEndedReturningLegacy`
  jumps straight to one board; `pillie://debug/trial-end-paywall` opens the
  real trial-end wall from Home (hard by default,
  `terms=soft` for the closable wall). Don't relaunch after it: a relaunch
  drops the debug clock that keeps the trial expired.
  `references/state-setup.md`.

## Driving it with flows

- `flows/trial-length-seven-days.flow` (trial_length_v1) — `?trialLength=seven_days`
  pins the 7-day arm. Proves the onboarding grant's trial line ("next 7 days"),
  the Today indicator and `TrialStatusSheet` three days in ("5 days left",
  "Day 3"), and the hard trial-end wall, with no "14 days" on any of them. The
  wall is the honest paywall board, which names no length.
- `flows/early-gift-offer.flow` — day 0: the gift screen before What's New,
  Later, the Home row, no return after a relaunch, Open reopens it, day 27.
- `flows/early-gift-thanks.flow` — `claimed=1` on day 10 and on the day-31
  wall: the thank-you once, then Home without the gift row.
- `flows/early-gift-required.flow` — day 31 with and without a trial grant:
  no Later, Restore purchases, back after a relaunch; day 30 still waits.
- `flows/early-gift-off.flow` — `code=0` (no metadata): no gift on day 0 or
  day 31.
- `flows/early-gift-locales.flow` — the gift screen and the thank-you in
  German and Japanese.
- `flows/paywall-restore.flow` — every restore outcome without RevenueCat,
  through `pillie://debug/restore-outcome?result=error|none|restored|clear`.
  On the hard trial-end board: error alert, then Try again into the
  no-subscription alert, then a restore that drops the wall. Then the
  Settings > Pillie Plus door: error alert and Contact support into the mail
  fallback. `log start` / `log stop` keep the analytics mirror in `app.log`;
  grep it for `restore_` to see `surface`, `reason`, and `error_category`.
- `flows/paywall-success.flow` (ENG-172) — the success screen without
  StoreKit: `success=annual|monthly|lifetime|restored|trial` on
  `/trial-end-paywall` or `/honest-paywall` plays it 1.2 s after the wall
  settles, with fixed prices. Records the motion, then shots of the hard wall
  (yearly, free week), the soft wall restore, a during-trial lifetime with
  Back to today, and de. Under Reduce Motion
  (`simctl spawn <udid> defaults write com.apple.Accessibility ReduceMotionEnabled -bool true`)
  the same links show the two-fade path.
- `flows/paywall-trial-end-link.flow` opens the hard and the closable trial-end
  walls from Home through `/trial-end-paywall`, with no developer menu.
- `flows/paywall-extend-offer.flow` (ENG-172, ENG-325) — the trial-end wall
  offers 7 more days free once per device (Keychain), after a cancelled Apple
  sheet or an empty restore. The card reads the custom `extend` package from
  `offerings.current` only, so each price-test arm sells its own plan.
  `pillie://debug/trial-end-extend?arm=default|v2` serves that arm's fixture
  offering (annual.extend at $29.99, annual.extend.v2 at $39.99) through the
  same lookup, and `/purchase-outcome?result=cancelled|trial` ends the purchase
  without StoreKit, logging `Pillie QA purchase product=… offering=…` to
  `app.log`. Shots: each arm's cancel card and its accepted success screen,
  Not now and the plans-only relaunch (declined is final), the classic design's
  card, the restore card with its chip, the notifications-off card ("Last day
  to cancel"), and de, fi and ru for truncation.
- `flows/paywall-no-extend-offer.flow` (ENG-325) — `arm=none` reads the real
  Test Store offerings: the current one has no `extend` package, so a
  cancelled sheet, a forced `trigger=cancel` and an empty restore all stay on
  the plans. The old `trial_end_extend` offering still sells annual.extend; the
  card must never reach it.
- `flows/paywall-winback-open.flow` (ENG-173, ENG-175) — taps on the win-back
  pushes, simulated with `pillie://debug/winback-open?slot=N`. After Not now
  on the extend card, slots 4 and 1 open the plain trial-end wall and never
  raise the card again. Slot 3 is retired, so `slot=3` is refused. `app.log`
  carries `winback_notification_opened` and `paywall_viewed source=winback`.
- `flows/paywall-lifetime-tile.flow` — on the hard trial-end board: three
  tiles with Year selected; a tap on "Cancel anytime" with a restore outcome
  armed raises no alert and logs no `restore_started`; the Lifetime tile
  turns the CTA into "… one-time …" with "One payment. No renewal." and logs
  `paywall_plan_selected plan=lifetime`; Restore purchases raises "No
  Subscription Found". Then the Settings > Pillie Plus door's three tiles.
  The Test Store offering has no lifetime package, so the flow stands one in
  with `pillie://debug/paywall-lifetime?price=…` and clears it at the end.
- `flows/paywall-boards.flow` — for each of `duringTrial`, `settingsFree`,
  `trialEndedReturningLegacy`, `trialEndedReturningHard`: `launch`, open the
  debug deep link (each call completes onboarding and seeds its own
  `DebugQA` scenario, so no `/plus-home` landing step is needed first), wait
  for the board's title, shoot it, and dismiss (Close) the three dismissible
  boards. The hard-paywall board is deliberately left on screen — it isn't
  dismissible — and the next board starts from a fresh `launch` instead of
  trying to leave it.
- `flows/paywall-classic-boards.flow` — the `classic` arm through
  `design=classic`: `duringTrial`, `trialEndedReturningLegacy` and
  `trialEndedReturningHard`, each checked for its 2c8062a title and the
  Terms and Privacy links, then `design=none` so later flows see S3. A run
  that fails early leaves `classic` pinned, so every S3 paywall flow opens
  `/honest-paywall?design=none` first. The classic boards and
  `paywall-large-text.flow` also open `/trial-clear` before their first
  board: `paywall-boards.flow` ends on the hard wall, whose expired trial
  would auto-present on launch and swallow the board's post.
- `flows/paywall-large-text.flow` — both designs at AccessibilityL (the
  `-UIPreferredContentSizeCategoryName` launch argument), English and German:
  the S3 purchase label wraps inside the capsule, scrolled copy fades out under
  the top fade before the status bar and the X, and the classic days badge
  grows with its digits.
- Not driven by a flow, and why:
  - `paywall-plus-upsell` is reachable only from `features/settings.md`'s
    locked rows on a free account, not from a debug deep link, and its
    "Get Pillie Plus"/"Restore" buttons lead into real purchase/restore code
    — `flows/settings-editors.flow`'s shots of the locked rows are the only
    proof, and even those don't tap into the sheet.
  - `paywall-commerce-access-verification` has no debug deep link or
    developer-menu scenario that forces it to stay visible — it resolves
    inside a `.task` almost immediately against `Configuration.storekit`, and
    nothing in this app toggles RevenueCat offline from a URL. Any shot of it
    is incidental, not a repeatable proof; don't write a flow that assumes
    it's still on screen after a `wait`.
  - Known red on main as of 2026-10-06 on the Namespace simulator:
    `paywall-restore.flow` at its "Try again" step (the no-subscription
    alert never shows after Try again). Compare with main before blaming a
    branch. `paywall-trial-end-link.flow` was red too: a deep link landing
    while the wall was up re-presented it before the old cover's late
    onDismiss cleared it. HomeView now waits for that onDismiss (ENG-172
    branch); the flow passes locally.

## Gotchas

- **Never tap** `#earlyGiftClaim` (it opens Apple's offer code redemption),
  `paywall.action.upgrade` ("Get Pillie Plus"), a recurrence
  toggle's underlying purchase button, `#commerceAccessRestoreButton`, or a
  `PlusUpsellSheet`'s "Restore" — the scheme's `Configuration.storekit` has
  real sandbox products, and a completed purchase/restore flips
  `SubscriptionManager.shared.hasEntitlement` for the rest of the run.
  The CTA counts too, on every tile: it opens a RevenueCat Test Store
  purchase sheet. With `/paywall-lifetime` set, a Lifetime CTA tap shows the
  offerings-unavailable alert, since no real lifetime package backs it.
  The one exception: after `pillie://debug/restore-outcome?result=…`, a
  Restore tap never reaches RevenueCat until `result=clear` or a relaunch.
- On a free Home the "Pillie+, App blocking" card (@206,816) overlaps the
  Settings tab's center, and a center tap can open the paywall with its
  purchase CTA under your next tap. `paywall-restore.flow` taps the tab with
  `tap --label Settings --element-type Button`. If a "Test Store Purchase"
  sheet ever appears, tap its Cancel.
- An install that already holds the hard-board state does not re-present it
  from the `board=trialEndedReturningHard` link alone; relaunch after the
  link (`paywall-restore.flow` does).
- `board=trialEndedReturningHard` resolves to
  `HonestPaywallChrome(showsClose: false, allowsInteractiveDismiss: false)`
  (`HonestPaywallStoryFactory.swift` `chrome(for:)`) — don't add a Close tap
  or a swipe-dismiss step for it.
- `board=duringTrial` / `settingsFree` present through a `NotificationCenter`
  post (`.pillieDebugPresentHonestPaywall`, `PillieApp.swift`, observed in
  `HomeView.swift:644-654`), which needs `HomeView` mounted to receive it;
  `board=trialEndedReturningHard` / `trialEndedReturningLegacy` present
  through the ordinary auto-present path
  (`HomeView.autoPresentTrialEndPaywallIfNeeded`, `HomeView.swift:180-201,
  511`) once `DebugQA`'s scenario clears the one-shot flag. Both paths land
  through Home's own view lifecycle — a deep link opened before onboarding
  has ever completed on this install has nothing mounted to react, so it may
  need a first `/plus-home` (or any onboarding-completing) pass on a truly
  fresh install.
- Copy is generated per board from live localized strings
  (`HonestPaywallStoryFactory`, `CommercePresentation`) — the strings cited
  here are the `en` values in `Commerce.xcstrings` at the time of writing;
  re-read the dump before trusting them for another locale or after a copy
  change.
- `pillie://debug/honest-paywall?board=settingsFree` is unreliable: it applies `existingUserTrialAnnouncement`, whose one-shot announcement sheet ("Your next two weeks are on us.") can cover the paywall, and after the first run the sheet no longer shows either. `paywall-boards.flow` skips that board. Verified live 2026-09-26.
- The duringTrial post can land before Home subscribes. `paywall-boards.flow` waits for `Today` after every `launch`, before the link.
- `flows/paywall-frames.flow` - frames while the during-trial board, the Settings board, the
  soft trial-end wall and the What's New panel each rise, with the boards scrolled. Each
  board comes up through a debug link, so the frame watch charges its rise to the `openurl`
  step, which it counts as the harness. Read the total for this flow, not the app figure.
