//
//  ReviewAsk.swift
//  Pillie
//
//  When Pillie calls Apple's `requestReview` on its own (ADR 0010). Three moments, each asked
//  once per install, at least `gapDays` after the previous automatic ask. A moment whose
//  condition holds while the gap blocks it stays pending and is asked at the next calm moment
//  after the gap. Apple shows its prompt at most 3 times in 365 days, so three moments never
//  waste a call, and Pillie never checks whether Apple showed it.
//
//  What is ready is read live at ask time and never stored. Only the asks, and the gift's
//  thank-you, are kept.
//

import Foundation
import os

nonisolated enum ReviewAsk {
    /// The moments, in priority order: when two are ready, the first asks.
    nonisolated enum Moment: String, Codable, CodingKeyRepresentable, CaseIterable {
        /// She claimed the early gift and closed its thank-you.
        case giftClaimed = "gift_claimed"
        /// Her streak reached the method's threshold with a check-in made in the app.
        case earlyStreak = "early_streak"
        /// The day after she planted her first seed: a living plant from before today.
        case firstSeed = "first_seed"
    }

    /// What may ask, once the screen is at rest. Sent through `\.reviewAsk`.
    nonisolated enum CalmMoment {
        /// A check-in logged on Home.
        case checkIn
        /// The gift's thank-you closed after a claim.
        case giftThanked
    }

    nonisolated struct Ledger: Codable, Equatable {
        /// When each moment asked. A moment asks once per install, ever.
        var asked: [Moment: Date] = [:]
        /// The gift's thank-you was closed after a claim. A restore that found a purchase is no claim.
        var giftThanked = false

        static let storageKey = "pillie_review_ask_ledger"
        /// The Home card's answer (ADR 0005). Read once, when no ledger is stored yet.
        static let cardAnsweredKey = "pillie_review_prompt_permanently_suppressed"
        private static let cardStateKeys = [
            cardAnsweredKey,
            "pillie_review_prompt_last_soft_dismissal",
            "pillie_review_prompt_soft_dismissal_count",
        ]
        private static let log = Logger(subsystem: "com.idrisskone.pillie", category: "review_ask")

        /// The stored ledger. An install that answered the Home card already had its streak ask, so its
        /// early streak counts as asked, long ago, so no gap runs from it. The card's state goes.
        static func load(from defaults: UserDefaults = .standard) -> Self {
            if let data = defaults.data(forKey: storageKey) {
                do {
                    return try JSONDecoder().decode(Self.self, from: data)
                } catch {
                    // An unreadable ledger may hide past asks. Count every moment as asked, so Pillie
                    // never asks twice or inside the gap; Rate Pillie still works.
                    log.error("review ask ledger read failed: \(error.localizedDescription, privacy: .public)")
                    var ledger = Self()
                    Moment.allCases.forEach { ledger.asked[$0] = .distantPast }
                    ledger.save(to: defaults)
                    return ledger
                }
            }
            var ledger = Self()
            if defaults.bool(forKey: cardAnsweredKey) {
                ledger.asked[.earlyStreak] = .distantPast
            }
            ledger.save(to: defaults)
            cardStateKeys.forEach(defaults.removeObject(forKey:))
            return ledger
        }

        /// Records that the gift's thank-you closed after a claim.
        static func recordGiftThanked(in defaults: UserDefaults = .standard) {
            var ledger = load(from: defaults)
            ledger.giftThanked = true
            ledger.save(to: defaults)
        }

        func save(to defaults: UserDefaults = .standard) {
            do {
                defaults.set(try JSONEncoder().encode(self), forKey: Self.storageKey)
            } catch {
                Self.log.error("review ask ledger save failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Days between two automatic asks.
    static let gapDays = 14

    /// Streak a method needs before the early streak moment: pill 3, patch 1, ring 2. A streak counts
    /// completed tasks, and the methods' cadences differ. Ring is 2 so the first insertion, made at
    /// setup, does not ask.
    static func streakThreshold(for method: ContraceptiveMethod) -> Int {
        switch method {
        case .pill: 3
        case .patch: 1
        case .ring: 2
        }
    }

    /// The moment to ask now, or nil: inside the gap after the last ask, or nothing ready that has
    /// not asked before.
    static func due(ready: Set<Moment>, ledger: Ledger, now: Date) -> Moment? {
        if let last = ledger.asked.values.max(),
           now < last.addingTimeInterval(TimeInterval(gapDays) * 86_400) {
            return nil
        }
        return Moment.allCases.first { ready.contains($0) && ledger.asked[$0] == nil }
    }
}

extension ReviewAsk {
    /// The moments whose condition holds now. Read when the ask runs, so a check-in undone while
    /// the screen settled asks nothing.
    @MainActor
    static func ready(ledger: Ledger, store: PillStore) -> Set<Moment> {
        var ready: Set<Moment> = []
        if ledger.giftThanked { ready.insert(.giftClaimed) }
        if store.reviewAskStreakIsReady() { ready.insert(.earlyStreak) }
        if GardenStore.savedGardenHasLivingPlant(plantedBefore: DayStamp(store.today)) { ready.insert(.firstSeed) }
        return ready
    }

    /// The moment due now, recorded as asked, or nil. The caller asks Apple for it.
    @MainActor
    static func takeDue(store: PillStore, now: Date) -> Moment? {
        var ledger = Ledger.load()
        guard let moment = due(ready: ready(ledger: ledger, store: store), ledger: ledger, now: now) else { return nil }
        ledger.asked[moment] = now
        ledger.save()
        return moment
    }
}
