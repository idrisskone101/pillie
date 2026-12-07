//
//  TrialEndExtendReminderTests.swift
//  PillieTests
//
//  The extend offer is gone. The day-5 warning stays only for someone who
//  already owns annual.extend and is still inside that free week.
//

import Foundation
import Testing
import UserNotifications
@testable import Pillie

struct TrialEndExtendReminderTests {
    private let extend = SubscriptionManager.extendAnnualProductID
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func `An extend free week keeps a reminder that has not come due`() {
        #expect(TrialEndExtendReminder.shouldKeep(
            isActive: true,
            productID: extend,
            willRenew: true,
            isTrial: true,
            fireDate: now.addingTimeInterval(86_400),
            now: now
        ))
        #expect(TrialEndExtendReminder.shouldKeep(
            isActive: true,
            productID: extend,
            willRenew: true,
            isTrial: true,
            fireDate: nil,
            now: now
        ))
    }

    @Test func `The reminder goes once the free week is no longer the truth`() {
        let ahead = now.addingTimeInterval(86_400)
        #expect(!TrialEndExtendReminder.shouldKeep(
            isActive: false, productID: extend, willRenew: true, isTrial: true, fireDate: ahead, now: now
        ))
        #expect(!TrialEndExtendReminder.shouldKeep(
            isActive: true, productID: extend, willRenew: false, isTrial: true, fireDate: ahead, now: now
        ))
        #expect(!TrialEndExtendReminder.shouldKeep(
            isActive: true, productID: extend, willRenew: true, isTrial: false, fireDate: ahead, now: now
        ))
        #expect(!TrialEndExtendReminder.shouldKeep(
            isActive: true,
            productID: SubscriptionManager.monthlyProductID,
            willRenew: true,
            isTrial: true,
            fireDate: ahead,
            now: now
        ))
        #expect(!TrialEndExtendReminder.shouldKeep(
            isActive: true, productID: extend, willRenew: true, isTrial: true, fireDate: now, now: now
        ))
        #expect(!TrialEndExtendReminder.shouldKeep(
            isActive: true,
            productID: extend,
            willRenew: true,
            isTrial: true,
            fireDate: now.addingTimeInterval(-60),
            now: now
        ))
    }

    @Test func `Customer info keeps a future extend reminder and drops any other plan`() {
        let center = InMemoryNotificationCenter()
        let manager = KeptNotificationManager.make(center: center, hasPlusAccess: { true })
        let calendar = Calendar(identifier: .gregorian)
        let ahead = now.addingTimeInterval(2 * 86_400)
        center.add(reminder(at: ahead, calendar: calendar)) { _ in }

        manager.reconcileTrialEndExtendReminder(
            isActive: true,
            productID: extend,
            willRenew: true,
            isTrial: true,
            now: now
        )
        #expect(center.pending.map(\.identifier) == [TrialEndExtendReminder.identifier])

        manager.reconcileTrialEndExtendReminder(
            isActive: true,
            productID: SubscriptionManager.annualProductID,
            willRenew: true,
            isTrial: true,
            now: now
        )
        #expect(center.pending.isEmpty)
        #expect(center.removedPendingIDs == [TrialEndExtendReminder.identifier])
    }

    private func reminder(at date: Date, calendar: Calendar) -> UNNotificationRequest {
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(
            identifier: TrialEndExtendReminder.identifier,
            content: UNMutableNotificationContent(),
            trigger: trigger
        )
    }
}
