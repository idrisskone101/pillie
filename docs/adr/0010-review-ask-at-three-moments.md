# Ask Apple for a review directly, at three calm moments

Status: accepted (supersedes [ADR 0005](0005-home-review-prompt-sentiment-gate.md), the Home review prompt)

The "Enjoying Pillie?" card on Home is gone. Pillie calls Apple's `requestReview` itself, once for each of three moments, with 14 days between automatic asks. A Rate Pillie row in Settings and a link on the What's New panel open the App Store's review page whenever the user wants.

## Why the card went

- App Review Guideline 5.6.1 says to use Apple's API to ask for reviews and disallows custom review prompts. A card that asks how you feel and sends only the happy answers on to Apple is that kind of prompt.
- It cost the ratings it was meant to protect: 85% of the people who saw the card never reached Apple's prompt.

## Decisions and reasons

**Three moments, each asked once** (`ReviewAsk.Moment`).

- `giftClaimed`: the user claimed the early gift and closed its thank-you.
- `earlyStreak`: the streak reached the method's threshold, pill 3, patch 1, ring 2. These are ADR 0005's thresholds, kept because they still mean "this has worked for a bit" for each method's cadence. A streak of one made only of the onboarding check-in still does not count.
- `firstSeed`: a living plant that was planted before today. A seed planted today waits for tomorrow.

Readiness is read live from the store and the saved garden when an ask is considered. Only the gift is recorded (`Ledger.giftThanked`), because nothing else remembers that the thank-you was closed.

**Fourteen days between automatic asks.** The next ask waits 14 days after any earlier one. A moment that comes due inside the gap stays pending and asks at the first calm moment after the gap. When more than one is due, the order is gift, streak, seed. Apple still caps its sheet at three times a year and may show nothing. Pillie records that it asked, not what Apple showed.

**Two calm triggers and one owner.** Only a check-in on Home and Done on the gift thank-you start an ask. `ReviewAskPresenter` sits on the app's root content. It waits until the app is active and nothing has been presented over the root for 2 seconds, then asks. The shake screen's way back and the What's New panel both count as busy. It gives up after 2 minutes, and the moment stays pending for the next trigger. Nothing asks during onboarding, and nothing rewards a review.

**Rate Pillie is the user's own choice.** The Settings row (More, after What's New) and the link under the What's New button open `apps.apple.com/app/id<appleID>?action=write-review`. They do not touch the ledger or the gap.

**Migration.** A user who answered the old card has `earlyStreak` marked as asked at `distantPast`, so the streak never asks again and starts no gap. The card's three keys are removed when the ledger is first stored.

**Telemetry stays coarse (ADR 0001, 0004).** `review_requested` carries `moment`. `rate_pillie_tapped` carries `source`, `settings` or `whats_new`. The four `review_prompt_*` events are gone.

## Consequences

- Unhappy users can reach Apple's sheet now. Pillie gives up the filtered star average for volume and for staying inside the guideline. Private feedback still has the Open Line in Settings.
- The Feedback Escape Hatch went with the card.
- `review_requested` counts asks, not sheets. Only a screenshot proves a sheet appeared; it is not in the app's accessibility tree.
- Debug builds ask only after `pillie://debug/review-ask` arms them, so the many flows that check in on Home never meet Apple's sheet. Release builds always ask. An invisible `#reviewAskDebug` marker shows the last result in Debug.
- Only a check-in on Home and the gift's thank-you send a calm moment. Check-ins from a notification action or an editor do not, so someone who only checks in from notifications waits for her next Home check-in.
- In-tree overlays (a wall drawn in place of Home) do not count as presented, so the rest check cannot see them.
- An unreadable ledger counts every moment as asked: Pillie never asks twice, and Rate Pillie still works.

## Alternatives considered

- **Keep the card and soften the wording.** Still a custom prompt in front of Apple's. Rejected.
- **Ask at every streak milestone.** Apple's three sheets a year would be spent in weeks, on the same kind of moment. Rejected for three different moments and a gap.
- **Ask the instant the moment happens.** The shake screen, the gift's thank-you or What's New is often still up, and the sheet would land on top of them. Rejected for the wait for a calm screen.
