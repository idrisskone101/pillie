//
//  ReminderLanguageTests.swift
//  PillieTests
//

import XCTest
@testable import Pillie

final class ReminderLanguageTests: XCTestCase {
    private var storedLanguage: String?

    override func setUp() {
        super.setUp()
        storedLanguage = UserDefaults.standard.string(forKey: AppLanguage.storageKey)
    }

    override func tearDown() {
        UserDefaults.standard.set(storedLanguage, forKey: AppLanguage.storageKey)
        super.tearDown()
    }

    func testCopyWithoutALocaleFollowsTheLanguagePickedInPillie() {
        UserDefaults.standard.set(AppLanguage.german.rawValue, forKey: AppLanguage.storageKey)

        XCTAssertEqual(PillieLocalization.string("notification.reminder.pill.title"), "Pillenzeit")
        XCTAssertEqual(PillieLocalization.string("notification.followup.title"), "Klopf, klopf")
    }

    func testSystemLanguageFallsBackToThePhone() {
        UserDefaults.standard.set(AppLanguage.system.rawValue, forKey: AppLanguage.storageKey)

        XCTAssertEqual(PillieLocalization.appLocale.identifier, Locale.current.identifier)
    }

    func testOnlyPendingRemindersWhoseWordsChangedAreRewritten() {
        typealias Wording = NotificationManager.ReminderWording
        let existing = [
            "a": Wording(title: "Pill o’clock", body: "Take today’s pill."),
            "b": Wording(title: "Knock knock", body: "Check in when you can."),
            "stale": Wording(title: "Old", body: "Old"),
        ]
        let new = [
            "a": Wording(title: "Pillenzeit", body: "Nimm die heutige Pille."),
            "b": Wording(title: "Knock knock", body: "Check in when you can."),
            "added": Wording(title: "New", body: "New"),
        ]

        XCTAssertEqual(NotificationManager.rewordedReminderIDs(existing: existing, new: new), ["a"])
    }
}
