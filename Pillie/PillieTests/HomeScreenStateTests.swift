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
    private static let setup = PlusSetupProgress(completed: [])
    private static let blocking = BlockingStatusCardContent(title: "Not set up", ctaTitle: "Set it up", isLocked: false)
    private static let protectionOff = ProtectionOffCardContent(title: "Off", detail: "Saved", ctaTitle: "Turn Plus on")
    private static let review = ReviewPromptCardContent(headline: "Enjoying?", body: "So far?", positiveTitle: "Yes", negativeTitle: "No")

    private static let travel = ReminderTravelNotice(
        fromIdentifier: "Asia/Tokyo",
        previous: ReminderTimeChange.Time(hour: 8, minute: 0),
        current: ReminderTimeChange.Time(hour: 15, minute: 0),
        at: Date(timeIntervalSince1970: 0)
    )

    /// The ticket's order, top wins (ENG-264).
    private static let order: [HomeStrip] = [
        .remindersOff,
        .reminderTravel(travel),
        .plusSetup(setup),
        .blockingSetup(blocking),
        .protectionOff(protectionOff),
        .reviewPrompt(review),
    ]

    private static func first(applying strips: [HomeStrip]) -> HomeStrip? {
        HomeStrip.first(
            remindersOff: strips.contains(.remindersOff),
            reminderTravel: strips.contains(.reminderTravel(travel)) ? travel : nil,
            plusSetup: strips.contains(.plusSetup(setup)) ? setup : nil,
            blockingSetup: strips.contains(.blockingSetup(blocking)) ? blocking : nil,
            protectionOff: strips.contains(.protectionOff(protectionOff)) ? protectionOff : nil,
            reviewPrompt: strips.contains(.reviewPrompt(review)) ? review : nil
        )
    }

    @Test func `nothing applies, the slot is empty`() {
        #expect(Self.first(applying: []) == nil)
    }

    @Test(arguments: order)
    func `a strip alone takes the slot`(strip: HomeStrip) {
        #expect(Self.first(applying: [strip]) == strip)
    }

    @Test func `of every pair, the higher strip wins`() {
        for (high, higher) in Self.order.enumerated() {
            for lower in Self.order.dropFirst(high + 1) {
                #expect(Self.first(applying: [lower, higher]) == higher, "\(higher) over \(lower)")
            }
        }
    }

    @Test func `with every strip applying, reminders off wins`() {
        #expect(Self.first(applying: Self.order) == .remindersOff)
    }

    @Test func `the review prompt is not read while a higher strip shows`() {
        var asked = false
        let strip = HomeStrip.first(
            remindersOff: false, plusSetup: nil, blockingSetup: nil,
            protectionOff: Self.protectionOff,
            reviewPrompt: { asked = true; return nil }()
        )
        #expect(strip == .protectionOff(Self.protectionOff))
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
    @Test func `the blocking line says off when apps are picked and the switch is off`() {
        #expect(HomeBlockingLineState.resolve(hasPlusAccess: true, hasAppsSelected: true, isAuthorized: true, isEnabled: true) == .on)
        #expect(HomeBlockingLineState.resolve(hasPlusAccess: true, hasAppsSelected: true, isAuthorized: true, isEnabled: false) == .off)
        #expect(HomeBlockingLineState.resolve(hasPlusAccess: false, hasAppsSelected: true, isAuthorized: true, isEnabled: true) == nil)
        #expect(HomeBlockingLineState.resolve(hasPlusAccess: true, hasAppsSelected: false, isAuthorized: true, isEnabled: false) == nil)
        #expect(HomeBlockingLineState.resolve(hasPlusAccess: true, hasAppsSelected: true, isAuthorized: false, isEnabled: false) == nil)
    }

    @Test func `a streak of zero has no chip, one shows it`() {
        let zero = HomeScreenState(streak: 0, strip: nil, card: .pack, tone: .due, blockingLine: nil)
        let one = HomeScreenState(streak: 1, strip: nil, card: .pack, tone: .done, blockingLine: nil)
        #expect(zero.streak == nil)
        #expect(one.streak == 1)
    }

    @Test func `patch and ring get the countdown card, the pill gets the pack`() {
        #expect(HomeCard(method: .pill) == .pack)
        #expect(HomeCard(method: .patch) == .countdown(.patch))
        #expect(HomeCard(method: .ring) == .countdown(.ring))
    }
}

struct HomeTakeActionTests {
    private let pill = DoseScheduleAction(
        date: Date(timeIntervalSince1970: 1_779_840_000),
        type: .pillActive,
        method: .pill,
        cycleDay: 17,
        cycleLength: 28
    )

    @Test func `a due pill takes, through the shake screen when the state asks for it`() {
        #expect(HomeTakeAction(.dueAction(pill, requiresShakeConfirm: true)) == .take(requiresShakeConfirm: true))
        #expect(HomeTakeAction(.dueAction(pill, requiresShakeConfirm: false)) == .take(requiresShakeConfirm: false))
    }

    @Test func `before the first reminder the card still takes, with no Took it chip`() {
        #expect(HomeTakeAction(.dueActionAwaitingFirstReminder(pill, requiresShakeConfirm: true)) == .take(requiresShakeConfirm: true))
    }

    @Test func `new pack day starts the pack and takes pill 1, taken is undo, nothing due has no button`() {
        #expect(HomeTakeAction(.refillDue) == .startPackAndTake)
        #expect(HomeTakeAction(.completed) == .undo)
        #expect(HomeTakeAction(.noActionDue) == nil)
    }

    @Test func `today's pill takes on a tap while it is due, and a taken or finished pack has no such tile`() {
        let regimen = PackRegimen(activeDays: 21, breakDays: 7)
        let due = PackCardLayout(regimen: regimen, todayIndex: 16)
        let finished = PackCardLayout(regimen: regimen, todayIndex: regimen.totalDays)
        #expect(HomeTakeAction.take(requiresShakeConfirm: true).tileIndex(in: due) == 16)
        #expect(HomeTakeAction.startPackAndTake.tileIndex(in: PackCardLayout(regimen: regimen, todayIndex: 0)) == 0)
        #expect(HomeTakeAction.undo.tileIndex(in: due) == nil)
        #expect(HomeTakeAction.take(requiresShakeConfirm: false).tileIndex(in: finished) == nil)
    }
}

struct HomeDueTagTests {
    @Test func `the first reminder wins, then a start after the reminder, then the time`() {
        #expect(HomeDueTag.resolve(awaitsFirstReminder: true, startedAfterReminder: true) == .firstReminder)
        #expect(HomeDueTag.resolve(awaitsFirstReminder: false, startedAfterReminder: true) == .dueToday)
        #expect(HomeDueTag.resolve(awaitsFirstReminder: false, startedAfterReminder: false) == .due)
    }
}
