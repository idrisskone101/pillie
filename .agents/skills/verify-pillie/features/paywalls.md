# Paywalls

Every paid-access surface funnels into `HonestPaywallHost` ->
`HonestPaywallScreen`, which renders one of a small set of "boards" from
`HonestPaywallBoard`. A separate, transient `commerceAccessVerification`
screen can appear while the app resolves RevenueCat/trial access. Copy and
CTAs change often; this file names the mechanism, not the wording.
`Views/Paywall/*.swift`, `Services/Paywall/*.swift`.

## Sub-features

Every board shares one layout (`ClassicPaywallView`, the paywall that won
the paywall_design_v1 test in Dec 2026): the board's title and subtitle over
its own header (days tile, stat tiles or Free / Plus cards), what Plus gives,
the stacked plan tiles, the CTA, and a footer with Restore purchases, Terms and
Privacy. The pink top (`PaywallPinkTop`) sits behind every board, the extend
offer and the success screen. The board is a `HonestPaywallMoment` plus a
`ClassicPaywallStory`, whose `plusList` is exactly one of two things, for
guideline 3.1.2(c): four tinted rows (`#paywallPlusRows`) during the trial and
on hard terms, or the "Included in Plus" list (`#paywallPlusIncludes`) on
legacy terms and the Free / Plus board. The garden row needs the garden switch
and hard terms, and reads differently with living plants; a legacy trial has
the other three rows. Scrolled content fades out below the status bar
(`PaywallStatusBarFade`), on the boards and on both full screens.

- `paywall-during-trial` (moment `duringTrial`) — "You still have Pillie
  Plus." with the days left in a coral tile and four "stays on" rows.
  Reached from Home's trial chip (`entry: .trialStatus`) or debug
  `board=duringTrial`. Dismissible (Close).
- `paywall-settings-free` (moment `settingsFree`) — Get Plus, with a Free
  card beside a Pillie Plus card. Reached from Settings' "Pillie Plus" row or
  a `PlusUpsellSheet`'s "Get Pillie Plus" CTA. Dismissible (Close).
- `paywall-trial-ended` (moment `trialEnded(terms)`) — shown once a trial has
  expired. With doses or a streak on record the header is "Your Pillie Plus
  trial is over." over stat tiles; without, it falls back to:
  - hard (post-cutover): "Your trial has ended." over the "comes back"
    rows, which the hard record board shows too, under its tiles. Both hard headers share the subtitle "Your daily reminders and app
    blocking are off. …", which the flows wait for. **Not dismissible**: no
    Close, purchase/restore is the only way out. Debug
    `board=trialEndedReturningHard`.
  - legacy (grandfathered, who keep free daily reminders): "Welcome back."
    over the Free / Pillie Plus cards, with Close and "Continue with free
    reminders". Debug `board=trialEndedReturningLegacy`.
  `ClassicPaywallStoryFactory.swift`, `HonestPaywallBoard.swift`
  (`HonestPaywallMoment.chrome`).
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
- `paywall-concept` (paywall_concept_v1) — the PostHog flag `paywall-concept`
  changes one block of the classic paywall per arm and nothing else. Every
  hard-terms board takes the arm and reports exposure, control included
  (`HonestPaywallBoard.exposure`); legacy boards and the free Settings board
  never do. No flag, or an unknown variant, is the control paywall with no
  exposure. `Services/Experiments/PaywallConceptExperiment.swift`.
  - `reviews`: a swipeable row of App Store review cards (`#paywallReviews`,
    `#paywallReviewCard.1`…) between the Plus rows and the plans. It takes the
    handwritten line's place. The wall leads with the reminders review on the
    pill; during the trial, and on the patch and ring, the trial review leads.
    The patch and ring never see the reminders one, so they get two cards.
    `Views/Paywall/PaywallReviewRow.swift`.
  - `garden`: on the trial-ended wall, one butter card (`#paywallGardenCard`)
    with the plant count, the streak and up to three of her plants replaces
    the stat tiles. Without a living plant, with the garden off, or during the
    trial, this arm shows control and still counts as exposed, so those
    installs dilute its result. `Views/Paywall/PaywallGardenCard.swift`.
  - `price_by_day`: the Year row reads "$29.99/year" in bold with a
    "9¢ a day" badge (the store's yearly price / 365, rounded up) instead of
    the monthly equivalent and the SAVE badge.
    `Services/Paywall/PaywallDailyPrice.swift`.
  - `lifetime`: Lifetime is a third plan under Month, with Year still
    selected. An offering without a lifetime package shows control, with
    no exposure.
  - Reading the arms in PostHog: control is exposed for everyone on hard terms, so
    filter control and the arm the same way. The exposure (`$feature_flag_called`)
    and every later event carry `paywall_concept_language` (`en`, `de`, `pt`) and
    `paywall_concept_has_living_plant`, set when the board opens
    (`PaywallConceptAudience`).
    - `reviews`, `lifetime`: `paywall_concept_language` = `en`.
    - `garden`: `paywall_concept_has_living_plant` = `true`.
    - `price_by_day`: no filter.
    - `lifetime` is exposed once the price loads, so its first `paywall_viewed` can
      come before the exposure and lack all three properties. Count viewers by the
      exposure. Control is also exposed when prices never load.
- `flows/paywall-wall-plus-elsewhere.flow` — the hard wall has no close button, so when Plus
  turns on without its own purchase or restore it shows "Plus is on" and lets her out.
- `flows/paywall-plan-ended.flow` — a paid plan set not to renew. Three days out the
  warning (2 days before, 20:00) and the end-day note are queued as `pillie_plan_end_*`
  in `app.log`; once it is over the hard wall reads "Your Pillie Plus has ended."
  with the trial wall's subtitle and chips. `Services/PlanEnd/`.
- `paywall-checkout-stack` (ENG-155) — three side-by-side plan cards: Month
  (`#paywallTile.monthly`), Year (`#paywallTile.annual`, selected by default,
  with the SAVE badge and per-month price), and Lifetime
  (`#paywallTile.lifetime`) only in the `lifetime` arm of `paywall-concept`
  and only when the offering has a lifetime package. Everyone else sees Year
  and Month; `pillie://debug/paywall-lifetime`
  still forces the tile for QA. The selected card is what the CTA buys and fires
  `paywall_plan_selected` with its `plan`. The reassurance
  (`#paywallReassurance`) is plain text: "Cancel anytime", or "One payment. No
  renewal." for Lifetime. The footer's "Restore" (`#paywallRestoreButton`, a11y label
  "Restore purchases") is the only control that restores; Terms
  (`#paywallTermsLink`) and Privacy (`#paywallPrivacyLink`) open the GitHub
  Pages legal docs. Close (`#paywallClose`) is pinned outside the scroll.
  `Services/Paywall/ClassicPaywallCheckoutBuilder.swift`,
  `Views/Paywall/ClassicPaywallCheckoutChrome.swift`.
- `paywall-success` (ENG-172, Paper S2c) — every honest-paywall purchase and
  restore, the extend offer included, ends on one full screen: the plans fade,
  one `.success` haptic fires, and the screen (`#paywallSuccessScreen`) fades in
  over the same pink top with the title ("…on again." after a trial or a
  restore), the plan chip, the Plus rows, the next reminder (left out
  when notifications are denied), the button ("Done" from Settings, else
  "Back to today") and the manage line (renewing plans only). Settled at
  1.14 s; Reduce Motion is two fades settled at 0.45 s. `HonestPaywallHost`
  keeps the board it opened on, so Plus turning on does not drop the screen.
  `Services/Paywall/PaywallSuccess.swift`, `Views/Paywall/PaywallSuccessScreen.swift`.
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

- `?paywallConcept=<arm>` pins the paywall_concept_v1 arm, one flow per arm. Each
  drops the pin first and at the end. Its notes name the exposure line; grep
  `app.log` for it after the run. `reviews` and `lifetime` run in English only:
  any other app language gets the control wall and no exposure. So do `garden`
  without a living plant and `lifetime` without a lifetime package.
  - `flows/paywall-concept-reviews.flow` — the hard wall in control and with the
    reviews, a swipe to the next card, the during-trial board, and the legacy
    wall unchanged.
  - `flows/paywall-concept-garden.flow` — the card over a 9-day garden on the wall, the
    stat tiles when nothing grows, and the card during the trial in English and German.
  - `flows/paywall-concept-price-by-day.flow` — the Year row at the US prices on
    the wall and during the trial, Month and the button unchanged.
  - `flows/paywall-concept-lifetime.flow` — control without a package, then the
    third plan, unselected and selected.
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
- `flows/paywall-trial-garden.flow` — a hard-paywall trial names the garden
  when it has living plants: the trial-end wall gets the garden subtitle, a
  third tile "plants growing" and the line under the tiles, and the paywall
  opened during the trial says the garden keeps growing. Its last shot resets the garden
  and shows today's wall unchanged.
- `flows/paywall-extend-offer.flow` (ENG-172, ENG-325) — the trial-end wall
  offers 7 more days free once per device (Keychain), after a cancelled Apple
  sheet or an empty restore. The card reads the custom `extend` package from
  `offerings.current` only, so each price-test arm sells its own plan.
  `pillie://debug/trial-end-extend?arm=default|v2` serves that arm's fixture
  offering (annual.extend at $29.99, annual.extend.v2 at $39.99) through the
  same lookup, and `/purchase-outcome?result=cancelled|trial` ends the purchase
  without StoreKit, logging `Pillie QA purchase product=… offering=…` to
  `app.log`. Shots: each arm's cancel card and its accepted success screen,
  Not now and the plans-only relaunch (declined is final), the restore card with its chip, the notifications-off card ("Last day
  to cancel"), and de, fi and ru for truncation.
- `flows/paywall-review-link.flow` — `pillie://review/paywalls`, the link the App Review
  notes give. `PaywallReviewPage` lists every `paywall_concept_v1` arm and the free week
  card at both prices, each the real `HonestPaywallScreen` on a sample record. It works in
  Release too, but not in a copy from the App Store (`PaywallReviewAccess`). The wall has no
  close, so each row adds a bar with `#paywallReviewClose`. Nothing is reported as exposure,
  and the one-time free week card is not spent. `Services/Paywall/PaywallReviewPreview.swift`.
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
  turns the CTA into "… once" with "One payment. No renewal." and logs
  `paywall_plan_selected plan=lifetime`; Restore purchases raises "No
  Subscription Found". Then the Settings > Pillie Plus door's three tiles.
  The Test Store offering has no lifetime package, so the flow stands one in
  with `pillie://debug/paywall-lifetime?price=…` and clears it at the end.
- `flows/paywall-boards.flow` — for each of `duringTrial`,
  `trialEndedReturningLegacy` and `trialEndedReturningHard`: `launch`, open
  the debug deep link, wait for the board's title, check its Plus rows
  or "Included in Plus" list and the Terms and Privacy links, shoot it, and dismiss (Close)
  the two dismissible boards. The hard-paywall board is deliberately left on
  screen — it isn't dismissible — and the next flow starts from a fresh
  `launch`. It and `paywall-large-text.flow` open `/trial-clear` before their
  first board: an expired trial left by an earlier flow would auto-present
  its wall on launch and swallow the board's post.
- `flows/paywall-large-text.flow` — the during-trial board at AccessibilityL
  (the `-UIPreferredContentSizeCategoryName` launch argument), English and
  German: the days badge grows with its digits and the board scrolls. Then the
  extend offer and the success screen at AccessibilityXXXL: the content scrolls
  under pinned buttons.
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
  (`HonestPaywallBoard.swift`, `HonestPaywallMoment.chrome`) — don't add a Close tap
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
  (`ClassicPaywallStoryFactory`, `CommercePresentation`) — the strings cited
  here are the `en` values in `Commerce.xcstrings` at the time of writing;
  re-read the dump before trusting them for another locale or after a copy
  change.
- `pillie://debug/honest-paywall?board=settingsFree` is unreliable: it applies `existingUserTrialAnnouncement`, whose one-shot announcement sheet ("Your next two weeks are on us.") can cover the paywall, and after the first run the sheet no longer shows either. `paywall-boards.flow` skips that board. Verified live 2026-09-26.
- The duringTrial post can land before Home subscribes. `paywall-boards.flow` waits for `Today` after every `launch`, before the link.
- `flows/paywall-frames.flow` - frames while the during-trial board, the Settings board, the
  soft trial-end wall and the What's New panel each rise, with the boards scrolled. Each
  board comes up through a debug link, so the frame watch charges its rise to the `openurl`
  step, which it counts as the harness. Read the total for this flow, not the app figure.
