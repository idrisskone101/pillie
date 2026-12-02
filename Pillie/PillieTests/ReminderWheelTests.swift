import Foundation
import Testing

@testable import Pillie

struct ReminderWheelTests {
    @Test func timesWrapAroundMidnight() {
        #expect(ReminderWheel.wrapped(-10) == 1430)
        #expect(ReminderWheel.wrapped(1445) == 5)
        #expect(ReminderWheel.minute(at: 1439.6) == 0)
        #expect(ReminderWheel.minute(at: -7) == 1433)
    }

    @Test func oneMinuteIsTenPoints() {
        #expect(ReminderWheel.pointsPerMinute == 10)
        #expect(ReminderWheel.pointsPerHour == 600)
    }

    @Test func slowReleaseStaysOnTheNearestMinute() {
        #expect(ReminderWheel.restingPosition(from: 486.6, glide: 490, speed: 100, allowsCoast: true) == 487)
        #expect(ReminderWheel.restingPosition(from: 486.4, glide: 520, speed: 249, allowsCoast: true) == 486)
    }

    @Test func aFlickCoastsToAWholeMinute() {
        #expect(ReminderWheel.restingPosition(from: 480, glide: 510.4, speed: 1000, allowsCoast: true) == 510)
    }

    @Test func aHardFlickCoastsUpToThreeTimesAsFar() {
        #expect(ReminderWheel.restingPosition(from: 480, glide: 630, speed: 2750, allowsCoast: true) == 780)
        #expect(ReminderWheel.restingPosition(from: 480, glide: 630, speed: 4000, allowsCoast: true) == 930)
        #expect(ReminderWheel.restingPosition(from: 480, glide: 630, speed: 9000, allowsCoast: true) == 930)
    }

    @Test func noCoastIsLongerThanHalfADay() {
        #expect(ReminderWheel.restingPosition(from: 480, glide: 0, speed: 9000, allowsCoast: true) == -240)
    }

    @Test func reduceMotionNeverCoasts() {
        #expect(ReminderWheel.restingPosition(from: 480.3, glide: 630, speed: 4000, allowsCoast: false) == 480)
    }

    @Test func everyMinuteCrossedTicksOnce() {
        var ticks = ReminderWheelTicks(position: 480)
        #expect(ticks.move(to: 480.4, at: 0) == nil)
        #expect(ticks.move(to: 480.6, at: 0.1) == .minute)
        #expect(ticks.move(to: 481.4, at: 0.2) == nil)
        #expect(ticks.move(to: 481.6, at: 0.3) == .minute)
        #expect(ticks.crossed == 2)
        #expect(ticks.played == 2)
    }

    @Test func theHourTicksStrongerFromEitherSide() {
        var ticks = ReminderWheelTicks(position: 538)
        #expect(ticks.move(to: 539, at: 1) == .minute)
        #expect(ticks.move(to: 540, at: 2) == .hour)
        #expect(ticks.move(to: 541, at: 3) == .minute)
        #expect(ticks.move(to: 540, at: 4) == .hour)
        #expect(ticks.move(to: 539, at: 5) == .minute)
    }

    @Test func midnightIsAnHourInBothDirections() {
        var forward = ReminderWheelTicks(position: 1439)
        #expect(forward.move(to: 1440, at: 1) == .hour)
        #expect(forward.move(to: 1441, at: 2) == .minute)
        var back = ReminderWheelTicks(position: 1)
        #expect(back.move(to: 0, at: 1) == .hour)
        #expect(back.move(to: -1, at: 2) == .minute)
        #expect(back.move(to: -60, at: 3) == .hour)
    }

    /// 300 minutes in one second at 120 frames a second: thirty ticks, not three hundred.
    @Test func aFastSpinThinsTicksAndKeepsTheHours() {
        var ticks = ReminderWheelTicks(position: 480)
        for frame in 1...120 {
            _ = ticks.move(to: 480 + Double(frame) * 2.5, at: Double(frame) / 120)
        }
        #expect(ticks.crossed == 300)
        #expect(ticks.played == 30)
        // 9:00, 10:00, 11:00 and 12:00. 13:00 arrives on the last frame, inside the gap.
        #expect(ticks.playedHours == 4)
    }

    @Test func anHourPassedDuringASkippedTickIsPaidByTheNext() {
        var ticks = ReminderWheelTicks(position: 538)
        #expect(ticks.move(to: 539, at: 1.000) == .minute)
        #expect(ticks.move(to: 540, at: 1.010) == nil)
        #expect(ticks.move(to: 541, at: 1.040) == .hour)
    }

    @Test func hourLabelsFollowTheLocale() {
        let hour = ReminderTimeText.hourLabel(hour: 8, locale: Locale(identifier: "en_US"))
        #expect(hour.replacingOccurrences(of: "\u{202F}", with: " ") == "8 AM")
        #expect(ReminderTimeText.make(minutes: 485, locale: Locale(identifier: "en_US")).time == "8:05")
    }
}
