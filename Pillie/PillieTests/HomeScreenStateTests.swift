//
//  HomeScreenStateTests.swift
//  PillieTests
//
//  Home's A2 frame (ENG-259): which strip wins the slot, the card's state
//  colour, and the streak chip's zero rule. Value types only.
//

import Foundation
import Testing

@testable import Pillie

struct HomeStripTests {
    private let protectionOff = ProtectionOffCardContent(title: "Off", detail: "Ended", ctaTitle: "Turn on")
    private let setup = PlusSetupProgress(completed: [])

    @Test func `nothing applies, the slot is empty`() {
        #expect(HomeStrip.first(
            remindersOff: false, plusSetup: nil, protectionOff: nil,
            blockingSetup: nil, refill: false, reviewPrompt: nil
        ) == nil)
    }

    @Test func `reminders off wins over every other strip`() {
        #expect(HomeStrip.first(
            remindersOff: true, plusSetup: setup, protectionOff: protectionOff,
            blockingSetup: nil, refill: true, reviewPrompt: nil
        ) == .remindersOff)
    }

    @Test func `plus setup comes before the protection off card`() {
        #expect(HomeStrip.first(
            remindersOff: false, plusSetup: setup, protectionOff: protectionOff,
            blockingSetup: nil, refill: true, reviewPrompt: nil
        ) == .plusSetup(setup))
    }

    @Test func `refill shows once nothing above it applies`() {
        #expect(HomeStrip.first(
            remindersOff: false, plusSetup: nil, protectionOff: nil,
            blockingSetup: nil, refill: true, reviewPrompt: nil
        ) == .refill)
    }

    @Test func `the review prompt is not read while a higher strip shows`() {
        var asked = false
        let strip = HomeStrip.first(
            remindersOff: false, plusSetup: nil, protectionOff: protectionOff,
            blockingSetup: nil, refill: false,
            reviewPrompt: { asked = true; return nil }()
        )
        #expect(strip == .protectionOff(protectionOff))
        #expect(asked == false)
    }
}

struct HomeCardToneTests {
    @Test func `a pill to take is coral, and amber once it is late`() {
        #expect(HomeCardTone.resolve(isDone: false, isRefillDue: false, hasDueAction: true, isLate: false, isBreak: false) == .due)
        #expect(HomeCardTone.resolve(isDone: false, isRefillDue: false, hasDueAction: true, isLate: true, isBreak: false) == .late)
    }

    @Test func `taken today is sage`() {
        #expect(HomeCardTone.resolve(isDone: true, isRefillDue: false, hasDueAction: true, isLate: true, isBreak: false) == .done)
    }

    @Test func `a break with nothing to take is lavender, a sugar pill is coral`() {
        #expect(HomeCardTone.resolve(isDone: false, isRefillDue: false, hasDueAction: false, isLate: false, isBreak: true) == .rest)
        #expect(HomeCardTone.resolve(isDone: false, isRefillDue: false, hasDueAction: true, isLate: false, isBreak: true) == .due)
    }

    @Test func `a patch wearing day is sage, a new pack day is coral`() {
        #expect(HomeCardTone.resolve(isDone: false, isRefillDue: false, hasDueAction: false, isLate: false, isBreak: false) == .done)
        #expect(HomeCardTone.resolve(isDone: false, isRefillDue: true, hasDueAction: false, isLate: false, isBreak: false) == .due)
    }
}

struct HomeScreenStateTests {
    @Test func `a streak of zero has no chip, one shows it`() {
        let zero = HomeScreenState(streak: 0, strip: nil, card: .pack, tone: .due, showsBlockingLine: false)
        let one = HomeScreenState(streak: 1, strip: nil, card: .pack, tone: .done, showsBlockingLine: false)
        #expect(zero.streak == nil)
        #expect(one.streak == 1)
    }

    @Test func `patch and ring get the countdown card, the pill gets the pack`() {
        #expect(HomeCard(method: .pill) == .pack)
        #expect(HomeCard(method: .patch) == .countdown(.patch))
        #expect(HomeCard(method: .ring) == .countdown(.ring))
    }
}
