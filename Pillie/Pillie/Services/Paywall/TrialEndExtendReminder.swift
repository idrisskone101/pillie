//
//  TrialEndExtendReminder.swift
//  Pillie
//

import Foundation
import UserNotifications

/// The renewal reminder the extend offer card promises: two days before the
/// charge at the trial-warning hour. Its id sits outside every managed
/// reminder prefix, so reminder replans never touch it.
enum TrialEndExtendReminder {
    static let identifier = "pillie_trial_end_extend_renewal"
    static let requestKindValue = "trialEndExtendRenewal"

    /// Nil when the timeline has no reminder day (a trial of two days or less).
    static func request(
        offer: TrialEndExtendOffer,
        calendar: Calendar,
        locale: Locale
    ) -> UNNotificationRequest? {
        guard let reminder = offer.timeline.reminder else { return nil }
        let dates = TrialEndExtendDates(calendar: calendar, locale: locale)

        let content = UNMutableNotificationContent()
        content.title = PillieLocalization.formatted(
            "notification.trial_end_extend.title",
            table: "Notifications",
            locale: locale,
            arguments: dates.monthDay(offer.timeline.charge)
        )
        content.body = PillieLocalization.formatted(
            "notification.trial_end_extend.body",
            table: "Notifications",
            locale: locale,
            arguments: offer.product.priceDisplay,
            dates.monthDay(offer.timeline.lastDayToCancel(calendar: calendar))
        )
        content.sound = .default
        content.userInfo = [NotificationManager.PayloadKey.requestKind: requestKindValue]

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: reminder)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }

    /// Keep the pending warning only while an extend annual is still in its
    /// free week and set to renew, and the warning itself is still ahead.
    /// A missing fire date counts as still ahead: the request is the promise,
    /// and a rebuild must not cancel it just because the date could not be read.
    static func shouldKeep(
        isActive: Bool,
        productID: String?,
        willRenew: Bool,
        isTrial: Bool,
        fireDate: Date?,
        now: Date
    ) -> Bool {
        guard isActive, willRenew, isTrial,
              let productID, SubscriptionManager.extendAnnualProductIDs.contains(productID)
        else { return false }
        guard let fireDate else { return true }
        return fireDate > now
    }
}
