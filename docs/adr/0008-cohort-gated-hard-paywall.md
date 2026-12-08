# Cohort-Gated Hard Paywall After the Reverse Trial

Status: accepted (supersedes ADR 0007's free-forever and one-shot trial-end decisions for new installs)

Production evidence through 2026-08-01 showed that retained users value Pillie, but the optional free exit removes the purchase decision: 35 of 35 expired-trial users chose Continue Free and none purchased. Pillie will keep the 14-day Reverse Trial and end the free tier for every new install, while grandfathering existing installations. PRD: issue #257.

## Decisions and reasons

**Terms are fixed when the grant is persisted.** `trialGrantDate` remains the read-only Keychain-backed clock input. A fresh install receives hard-paywall terms; pre-existing app state is grandfathered into legacy terms. The app records an immutable install assignment before onboarding state can change, and persists it beside the grant in the Keychain, so an existing installation or trial never changes cohorts mid-trial or after reinstall. Existing-user update grants are explicitly legacy.

**The 14-day Reverse Trial and `pillie_plus` entitlement stay unchanged.** Both cohorts receive the same full Plus trial. Active monthly, annual, or lifetime purchases unlock the same existing `pillie_plus` entitlement; there is no entitlement migration and no feature-specific paid predicate.

**Legacy remains legacy.** A grandfathered trial still reaches the dismissible trial-end offer, may Continue Free, and retains the existing reminder-only behavior. Already-expired users remain usable and can reach the lifetime option from ordinary Plus upsells.

**Post-cutover expiry is a hard wall.** The expired-trial cover has no close or Continue Free action, ignores ADR 0007's one-shot shown flag, and reappears on launch until Plus is active. Foreground access reconciliation also re-runs presentation when a trial expires while Pillie was suspended. Restore Purchases remains available on the wall.

**RevenueCat offering metadata is the kill switch.** The current offering's Boolean `hard_paywall_enabled` is refreshed on launch. Explicit `false` restores legacy terms for hard-paywall cohorts without an app update, including a one-time legacy expiry surface after a hard wall was previously shown. Missing or malformed metadata keeps the ratified hard-paywall default enabled. Auto-presentation waits for the first configuration refresh so an active rollback cannot briefly show the hard wall from stale launch state.

**Lifetime is a secondary bridge, not a new entitlement.** `com.idrisskone.pillie.plus.lifetime` is a USD 69.99 non-consumable. RevenueCat must expose it as the current offering's lifetime package and map it to `pillie_plus`. Trial-end and ordinary Plus upsell surfaces resolve that same product identifier and use the same purchase and restore validation as subscriptions.

## Measurement and privacy

Trial-end `paywall_viewed`, plan-selection, purchase, and restore events carry the closed `trial_terms_cohort = pre_cutover | post_cutover` property. The existing `cohort = blocker_configured | reminder_only` wire contract remains intact, with the same value also exposed as the explicit `paywall_variant` alias. No grant date, schedule, health data, user text, or other identifier is captured. RevenueCat remains authoritative for completed paid conversion and renewal data.

## Consequences

- Shipping at any time is safe because the immutable installation assignment selects hard-paywall terms for new installs and legacy terms for grandfathered installs.
- An offline or failed RevenueCat offerings refresh uses the ratified enabled default; a successful later launch still picks up an operator rollback.
- App Store Connect configuration and RevenueCat package/entitlement mapping are operational release dependencies; attaching a build or submitting a version is not part of this decision.
- ADR 0007 continues to govern trial granting, duration, Plus Access, warnings, and legacy expiry behavior.

## 2026-12-08: legacy ends with a 7-day sunset

Version 3 ends free reminders for grandfathered installs too. "Legacy remains legacy" above now holds only while the kill switch is off.

**One value, recorded once.** `LegacySunset` holds the moment a non-paying pre-cutover install first opened version 3. It is saved in the Keychain beside the grant, so a reinstall cannot restart it, and clearing the grant keeps it. `LegacySunsetStart` records it once the install has finished onboarding, RevenueCat has answered, the hard paywall is enabled, and the install has no Plus access. An install with Plus or a running trial gets no sunset. If that access lapses later, the sunset starts then. Post-cutover installs never get one.

**Terms flip when the free days end.** The sunset gives 7 more free days: the last free day is the start day plus 7, and reminders stop at the local midnight after it. `HardPaywallPolicy.terms` returns hard-paywall terms for a pre-cutover install only once its sunset has ended. During the free days, and with no sunset recorded, the terms stay legacy. `SubscriptionManager.trialEndTerms` is that one resolution, recomputed on every access refresh (launch, foreground, local midnight, clock change, entitlement change, kill-switch change), so Home, blocking, and reminders re-read it at the boundary.

**No grant is needed for the wall.** An install that was entitled when the existing-user trial ran has no trial grant. The trial-end content, auto-presentation, and board resolver accept an ended sunset in place of a grant.

**What the user sees.** A thank-you notice shows once over Home and wins over What's New, which waits for the next Home pass. Home shows a "Free until" chip and a strip ranked just below reminders-off. The plans screen is the classic layout with Close for every `paywall_design_v1` arm, and it is not an experiment exposure. After the free days the wall is the classic hard wall with no Close. Three notices fire: 3 days before the last free day at 20:00, on the last free day at 10:00, and the next day at the reminder time. Dose reminders are planned up to the sunset's end. Win-backs key off the same moment, without the expiry-day slot, which the third notice replaces. Plus users get none of this.

**An early lifetime price, only when it exists.** These installs read the RevenueCat offering `early_user`. A lifetime package with product `com.idrisskone.pillie.plus.lifetime.early` adds a Lifetime row at its StoreKit price. Without that package, every lifetime mention is hidden. No price is written in the app.

**The kill switch still rolls everyone back.** With `hard_paywall_enabled` false, no sunset starts, a recorded one is ignored, and terms are legacy.

Trial-end paywall events from a pre-cutover install on hard terms carry `source = legacy_sunset`. The plans screen reports `surface = legacy_sunset`.
