//
//  TrialEndExtendOfferCardTests.swift
//  PillieTests
//
//  The extend offer card's words and dates and its renewal reminder, built
//  for a Wed Oct 7 2026 start.
//

import Foundation
import Testing
import UserNotifications

@testable import Pillie

struct TrialEndExtendOfferCardTests {
    private let english = Locale(identifier: "en_US")

    private var newYork: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func offer(_ trigger: TrialEndExtendTrigger = .sheetCancel, freeDays: Int = 7) -> TrialEndExtendOffer {
        let start = ISO8601DateFormatter().date(from: "2026-10-07T09:30:00-04:00")!
        return TrialEndExtendOffer(
            trigger: trigger,
            product: TrialEndExtendProduct(
                productID: "com.idrisskone.pillie.plus.annual.extend",
                priceDisplay: "$29.99",
                freeDays: freeDays,
                offeringID: "default"
            ),
            timeline: TrialEndExtendTimeline(start: start, freeDays: freeDays, calendar: newYork)!
        )
    }

    private func card(_ offer: TrialEndExtendOffer, remindersAllowed: Bool = true, locale: Locale? = nil) -> TrialEndExtendOfferCard {
        TrialEndExtendOfferCard.make(
            offer: offer,
            remindersAllowed: remindersAllowed,
            calendar: newYork,
            locale: locale ?? english
        )
    }

    @Test func `Cancel card reads the free week, the reminder and the price`() {
        let card = card(offer())

        #expect(card.restoreNote == nil)
        #expect(card.title == "Try Plus for\n7 more days.")
        #expect(card.subtitle == "No charge today. Cancel by Oct 12 to pay nothing.")
        #expect(card.freeDays == "7")
        #expect(card.stamp == "free days on Pillie Plus")
        #expect(card.stops == [
            .init(kind: .today, date: "Today", headline: "Plus is back on",
                  caption: "Reminders and app blocking work again."),
            .init(kind: .reminder, date: "Mon, Oct 12", headline: "We remind you",
                  caption: "A notification 2 days before you’re charged."),
            .init(kind: .charge, date: "Wed, Oct 14", headline: "$29.99 a year",
                  caption: "Charged after your 7 free days. Renews every year until you cancel."),
        ])
        #expect(card.cta == "Start my free week")
    }

    @Test func `Notifications off swaps the reminder for the last day to cancel`() {
        let middle = card(offer(), remindersAllowed: false).stops[1]

        #expect(middle == .init(
            kind: .lastDayToCancel,
            date: "Mon, Oct 12",
            headline: "Last day to cancel",
            caption: "Notifications are off, so we can’t remind you. Cancel in Settings by the end of the day."
        ))
    }

    /// Apple wants the cancel 24 hours before the charge, so the last whole day is two
    /// days before it, and never a day before the free days began.
    @Test func `The last day to cancel is a whole day before Apple's cutoff`() {
        let start = offer().timeline.start
        func lastDay(freeDays: Int) -> Date {
            offer(freeDays: freeDays).timeline.lastDayToCancel(calendar: newYork)
        }

        #expect(lastDay(freeDays: 7) == newYork.date(byAdding: .day, value: 5, to: start))
        #expect(lastDay(freeDays: 2) == start)
        #expect(lastDay(freeDays: 1) == start)
    }

    @Test func `Restore that found nothing adds the chip`() {
        #expect(card(offer(.restoreEmpty)).restoreNote == "No purchase found on this Apple Account")
    }

    @Test func `German dates come from the formatter`() {
        let card = card(offer(), locale: Locale(identifier: "de_DE"))

        #expect(card.subtitle == "Heute keine Kosten. Kündige bis zum 12. Okt. und du zahlst nichts.")
        #expect(card.stops.map(\.date) == ["Heute", "Mo. 12. Okt.", "Mi. 14. Okt."])
        #expect(card.stops.last?.headline == "$29.99 pro Jahr")
        #expect(card.stops.last?.caption == "Abbuchung nach deinen 7 Gratistagen. Verlängert sich jedes Jahr, bis du kündigst.")
    }

    @Test func `The free days read in the locale's digits`() {
        #expect(card(offer(), locale: Locale(identifier: "ar_EG")).freeDays == "\u{0667}")
    }

    @Test func `Reminder fires at 20:00 two days before the charge with the Lock Screen copy`() throws {
        let request = try #require(TrialEndExtendReminder.request(offer: offer(), calendar: newYork, locale: english))
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)

        #expect(request.identifier == "pillie_trial_end_extend_renewal")
        #expect(request.content.title == "Plus renews on Oct 14")
        #expect(request.content.body
            == "Your free week ends in 2 days, then Plus costs $29.99 a year. To stop it, cancel in Settings by Oct 12.")
        #expect(request.content.userInfo[SmartReminderDelivery.requestKindKey] as? String == "trialEndExtendRenewal")
        #expect(trigger.repeats == false)
        #expect(trigger.dateComponents.year == 2026)
        #expect(trigger.dateComponents.month == 10)
        #expect(trigger.dateComponents.day == 12)
        #expect(trigger.dateComponents.hour == 20)
        #expect(trigger.dateComponents.minute == 0)
    }

    @Test func `No reminder day means no request`() {
        #expect(TrialEndExtendReminder.request(offer: offer(freeDays: 2), calendar: newYork, locale: english) == nil)
    }
}
