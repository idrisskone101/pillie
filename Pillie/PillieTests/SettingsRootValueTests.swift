import Foundation
import Testing

@testable import Pillie

struct SettingsRootValueTests {
    private let english = Locale(identifier: "en_US")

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
}
