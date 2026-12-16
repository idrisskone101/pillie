//
//  ReviewAskTests.swift
//  PillieTests
//
//  When Pillie asks Apple for a review on its own (ADR 0010): three moments, each once per
//  install, two weeks apart, and the Home card's answer carried over.
//

import Foundation
import Testing

@testable import Pillie

struct ReviewAskTests {
    private let now = Date(timeIntervalSince1970: 1_780_000_000)

    private func daysAgo(_ days: Double) -> Date {
        now.addingTimeInterval(-days * 86_400)
    }

    private func defaults() throws -> UserDefaults {
        let name = "ReviewAskTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func `nothing ready asks nothing`() {
        #expect(ReviewAsk.due(ready: [], ledger: .init(), now: now) == nil)
    }

    @Test func `a ready moment asks on a first install`() {
        #expect(ReviewAsk.due(ready: [.earlyStreak], ledger: .init(), now: now) == .earlyStreak)
    }

    @Test func `the gift asks before the streak, and the streak before the seed`() {
        let all = Set(ReviewAsk.Moment.allCases)
        #expect(ReviewAsk.due(ready: all, ledger: .init(), now: now) == .giftClaimed)
        #expect(ReviewAsk.due(ready: [.earlyStreak, .firstSeed], ledger: .init(), now: now) == .earlyStreak)
    }

    @Test func `a moment asks once per install`() {
        let ledger = ReviewAsk.Ledger(asked: [.earlyStreak: daysAgo(400)])
        #expect(ReviewAsk.due(ready: [.earlyStreak], ledger: ledger, now: now) == nil)
    }

    @Test func `inside two weeks of an ask nothing asks, and the moment waits`() {
        let ledger = ReviewAsk.Ledger(asked: [.earlyStreak: daysAgo(13.9)])
        #expect(ReviewAsk.due(ready: [.firstSeed], ledger: ledger, now: now) == nil)
    }

    @Test func `the waiting moment asks once the two weeks are up`() {
        let ledger = ReviewAsk.Ledger(asked: [.earlyStreak: daysAgo(14)])
        #expect(ReviewAsk.due(ready: [.firstSeed], ledger: ledger, now: now) == .firstSeed)
    }

    @Test func `the gap runs from the latest ask`() {
        let ledger = ReviewAsk.Ledger(asked: [.giftClaimed: daysAgo(30), .earlyStreak: daysAgo(3)])
        #expect(ReviewAsk.due(ready: [.firstSeed], ledger: ledger, now: now) == nil)
    }

    @Test func `after all three nothing asks again`() {
        let ledger = ReviewAsk.Ledger(asked: [
            .giftClaimed: daysAgo(90), .earlyStreak: daysAgo(60), .firstSeed: daysAgo(30),
        ])
        #expect(ReviewAsk.due(ready: Set(ReviewAsk.Moment.allCases), ledger: ledger, now: now) == nil)
    }

    @Test func `streak thresholds follow the method`() {
        #expect(ReviewAsk.streakThreshold(for: .pill) == 3)
        #expect(ReviewAsk.streakThreshold(for: .patch) == 1)
        #expect(ReviewAsk.streakThreshold(for: .ring) == 2)
    }

    @Test func `a ledger saves and loads`() throws {
        let defaults = try defaults()
        let ledger = ReviewAsk.Ledger(asked: [.firstSeed: now], giftThanked: true)
        ledger.save(to: defaults)
        #expect(ReviewAsk.Ledger.load(from: defaults) == ledger)
    }

    @Test func `moments are stored by their analytics names`() throws {
        let data = try JSONEncoder().encode(ReviewAsk.Ledger(asked: [.giftClaimed: now]))
        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains("\"gift_claimed\""))
    }

    @Test func `an install that answered the Home card had its streak ask, with no gap after it`() throws {
        let defaults = try defaults()
        defaults.set(true, forKey: ReviewAsk.Ledger.cardAnsweredKey)
        defaults.set(now, forKey: "pillie_review_prompt_last_soft_dismissal")
        defaults.set(1, forKey: "pillie_review_prompt_soft_dismissal_count")

        let ledger = ReviewAsk.Ledger.load(from: defaults)

        #expect(ledger.asked == [.earlyStreak: .distantPast])
        #expect(ReviewAsk.due(ready: [.earlyStreak, .firstSeed], ledger: ledger, now: now) == .firstSeed)
        #expect(defaults.object(forKey: ReviewAsk.Ledger.cardAnsweredKey) == nil)
        #expect(defaults.object(forKey: "pillie_review_prompt_last_soft_dismissal") == nil)
        #expect(defaults.object(forKey: "pillie_review_prompt_soft_dismissal_count") == nil)
    }

    @Test func `an install that never answered the Home card starts with nothing asked`() throws {
        let defaults = try defaults()
        defaults.set(now, forKey: "pillie_review_prompt_last_soft_dismissal")
        #expect(ReviewAsk.Ledger.load(from: defaults) == ReviewAsk.Ledger())
        #expect(defaults.object(forKey: "pillie_review_prompt_last_soft_dismissal") == nil)
    }

    @Test func `the Home card's answer is read only once`() throws {
        let defaults = try defaults()
        let asked = ReviewAsk.Ledger(asked: [.giftClaimed: now])
        asked.save(to: defaults)
        defaults.set(true, forKey: ReviewAsk.Ledger.cardAnsweredKey)
        #expect(ReviewAsk.Ledger.load(from: defaults) == asked)
    }

    @Test func `an unreadable ledger counts every moment as asked, so nothing asks twice`() throws {
        let defaults = try defaults()
        defaults.set(Data("not json".utf8), forKey: ReviewAsk.Ledger.storageKey)
        let ledger = ReviewAsk.Ledger.load(from: defaults)
        #expect(Set(ledger.asked.keys) == Set(ReviewAsk.Moment.allCases))
        #expect(ReviewAsk.due(ready: Set(ReviewAsk.Moment.allCases), ledger: ledger, now: now) == nil)
        #expect(ReviewAsk.Ledger.load(from: defaults) == ledger)
    }

    @Test func `the gift's thank-you is recorded in the ledger`() throws {
        let defaults = try defaults()
        ReviewAsk.Ledger.recordGiftThanked(in: defaults)
        #expect(ReviewAsk.Ledger.load(from: defaults).giftThanked)
    }
}
