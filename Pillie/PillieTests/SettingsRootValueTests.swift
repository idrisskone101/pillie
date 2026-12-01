import Foundation
import Testing

@testable import Pillie

struct SettingsRootValueTests {
    private let english = Locale(identifier: "en_US")

    @Test func dragToTheLeftMovesToLaterTimes() {
        // 45 pt is 40 minutes on the ruler (11.25 pt per 10 minutes).
        #expect(ReminderRulerScale.position(from: 480, translation: -45, direction: 1) == 520)
        #expect(ReminderRulerScale.position(from: 480, translation: 45, direction: 1) == 440)
    }

    @Test func rightToLeftRulerRunsTheOtherWay() {
        #expect(ReminderRulerScale.position(from: 480, translation: -45, direction: -1) == 440)
    }

    @Test func slowReleaseRestsOnTheNearestMinute() {
        #expect(ReminderRulerScale.restingPosition(from: 480.4, velocity: 200, direction: 1, allowsFlick: true) == 480)
        #expect(ReminderRulerScale.restingPosition(from: 480.6, velocity: 0, direction: 1, allowsFlick: true) == 481)
    }

    @Test func flickCarriesUnlessMotionIsReduced() {
        // -1000 pt/s for 0.18 s is 180 pt, 160 minutes, capped at 120.
        #expect(ReminderRulerScale.restingPosition(from: 480, velocity: -1000, direction: 1, allowsFlick: true) == 600)
        #expect(ReminderRulerScale.restingPosition(from: 480, velocity: -1000, direction: 1, allowsFlick: false) == 480)
    }

    @Test func timesWrapAroundMidnight() {
        #expect(ReminderRulerScale.wrapped(-10) == 1430)
        #expect(ReminderRulerScale.wrapped(1445) == 5)
    }

    @Test func voiceOverStepsToTheNextFiveMinutes() {
        #expect(ReminderRulerScale.adjusted(480, increment: true) == 485)
        #expect(ReminderRulerScale.adjusted(483, increment: true) == 485)
        #expect(ReminderRulerScale.adjusted(483, increment: false) == 480)
        #expect(ReminderRulerScale.adjusted(480, increment: false) == 475)
        #expect(ReminderRulerScale.adjusted(1435, increment: true) == 0)
        #expect(ReminderRulerScale.adjusted(0, increment: false) == 1435)
    }

    @Test func oneHapticPerTickCrossed() {
        #expect(ReminderRulerScale.tickIndex(at: 479.9) == 47)
        #expect(ReminderRulerScale.tickIndex(at: 480) == 48)
        #expect(ReminderRulerScale.tickIndex(at: -0.5) == -1)
    }

    @Test func twelveHourTimeSplitsThePeriod() {
        let text = ReminderTimeText.make(minutes: 480, locale: english)
        #expect(text == ReminderTimeText(time: "8:00", period: "AM", periodLeads: false))
        #expect(ReminderTimeText.make(minutes: 1290, locale: english).period == "PM")
    }

    @Test func twentyFourHourTimeHasNoPeriod() {
        let text = ReminderTimeText.make(minutes: 1290, locale: Locale(identifier: "de_DE"))
        #expect(text == ReminderTimeText(time: "21:30", period: nil, periodLeads: false))
    }

    @Test func koreanPeriodLeads() {
        let text = ReminderTimeText.make(minutes: 480, locale: Locale(identifier: "ko_KR"))
        #expect(text.periodLeads)
        #expect(text.time == "8:00")
    }

    @Test func stepperMovesThroughTheAllowedValues() {
        let options = [5, 10, 15, 30]
        #expect(SettingsStepper.neighbor(of: 10, in: options, up: true) == 15)
        #expect(SettingsStepper.neighbor(of: 10, in: options, up: false) == 5)
        #expect(SettingsStepper.neighbor(of: 30, in: options, up: true) == nil)
        #expect(SettingsStepper.neighbor(of: 5, in: options, up: false) == nil)
        #expect(SettingsStepper.neighbor(of: 20, in: options, up: false) == 15)
    }

    @Test func blockingCountNamesAppsAndCategoriesApart() {
        func count(_ apps: Int, _ categories: Int) -> String {
            PausedAppsWording.count(BlockerSelectionState(applicationCount: apps, categoryCount: categories), locale: english)
        }
        #expect(count(4, 0) == "4 apps")
        #expect(count(1, 0) == "1 app")
        #expect(count(4, 1) == "4 apps and 1 category")
        #expect(count(4, 2) == "4 apps and 2 categories")
        #expect(count(0, 2) == "2 categories")
    }

    @Test func waitLineAgreesWithTheTotal() {
        let one = BlockerSelectionState(applicationCount: 1, categoryCount: 0)
        let many = BlockerSelectionState(applicationCount: 4, categoryCount: 2)
        #expect(PausedAppsWording.waitLine(one, locale: english) == "waits until you check in")
        #expect(PausedAppsWording.waitLine(many, locale: english) == "wait until you check in")
    }
}
