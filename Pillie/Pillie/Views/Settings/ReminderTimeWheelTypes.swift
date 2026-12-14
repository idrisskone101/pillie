//
//  ReminderTimeWheelTypes.swift
//  Pillie
//

import CoreGraphics
import Foundation

/// The geometry and the rules of the reminder wheel (feedback F6): a tick per
/// minute, 10 pt apart, so one minute is a distance a finger can hold; a
/// taller tick and a label every five minutes; the tallest on the hour. The
/// wheel has no thumb and no ends. It turns under a fixed pointer.
enum ReminderWheel {
    static let minutesPerDay = 1440
    static let minutesPerHour = 60
    static let minutesPerLabel = 5
    static let pointsPerMinute: CGFloat = 10
    static var pointsPerHour: CGFloat { pointsPerMinute * CGFloat(minutesPerHour) }

    /// A release slower than this (points a second) is someone placing a
    /// minute, so the wheel stays where the finger left it.
    static let coastSpeed: CGFloat = 250
    /// Faster releases coast further than the system's own glide, up to three
    /// times as far, so a hard flick crosses half a day.
    static let boostFromSpeed: CGFloat = 1500
    static let boostFullSpeed: CGFloat = 4000
    static let fullBoost: Double = 3
    static let longestCoastMinutes: Double = 720

    static func wrapped(_ minutes: Int) -> Int {
        ((minutes % minutesPerDay) + minutesPerDay) % minutesPerDay
    }

    /// The minute the pointer rests on at a continuous wheel position.
    static func minute(at position: Double) -> Int {
        wrapped(Int(position.rounded()))
    }

    /// Where the wheel comes to rest after a release at `position` (minutes,
    /// not wrapped). `glide` is where the system's own deceleration would end.
    /// Always a whole minute.
    static func restingPosition(
        from position: Double,
        glide: Double,
        speed: CGFloat,
        allowsCoast: Bool
    ) -> Double {
        guard allowsCoast, speed >= coastSpeed else { return position.rounded() }
        let carry = (glide - position) * boost(forSpeed: speed)
        return (position + min(max(carry, -longestCoastMinutes), longestCoastMinutes)).rounded()
    }

    static func boost(forSpeed speed: CGFloat) -> Double {
        let progress = (speed - boostFromSpeed) / (boostFullSpeed - boostFromSpeed)
        return 1 + (fullBoost - 1) * Double(min(max(progress, 0), 1))
    }

    /// The shortest way round from one time of day to another, in minutes:
    /// 23:50 to 00:10 is +20, not -1420.
    static func shortestDelta(from current: Int, to target: Int) -> Int {
        let delta = wrapped(target - current)
        return delta > minutesPerDay / 2 ? delta - minutesPerDay : delta
    }
}

/// Decides which haptic a wheel movement earns. One selection tick per minute
/// the pointer crosses and a stronger one on the hour, thinned when minutes
/// pass faster than a hand can tell apart, never queued. An hour passed during
/// a skipped tick is owed, and the next tick that plays pays it.
struct ReminderWheelTicks: Equatable {
    enum Tick: Equatable {
        case minute
        case hour
    }

    /// 30 ticks a second at most. A millisecond short, so a tick due exactly
    /// four 120 Hz frames after the last one is not lost to rounding.
    static let shortestGap: TimeInterval = 1.0 / 30 - 0.001

    private(set) var minute: Int
    private var lastTickTime: TimeInterval = -.infinity
    private var owesHour = false

    private(set) var crossed = 0
    private(set) var played = 0
    private(set) var playedHours = 0

    /// `position` is the wheel's continuous position in minutes, not wrapped.
    init(position: Double) {
        minute = Int(position.rounded())
    }

    mutating func move(to position: Double, at time: TimeInterval) -> Tick? {
        let next = Int(position.rounded())
        guard next != minute else { return nil }
        let passedHour = Self.passesHour(from: minute, to: next)
        crossed += abs(next - minute)
        minute = next
        guard time - lastTickTime >= Self.shortestGap else {
            owesHour = owesHour || passedHour
            return nil
        }
        lastTickTime = time
        let tick: Tick = passedHour || owesHour ? .hour : .minute
        owesHour = false
        played += 1
        if tick == .hour { playedHours += 1 }
        return tick
    }

    /// Whether a whole hour lies on the way, the arrival minute included.
    private static func passesHour(from: Int, to: Int) -> Bool {
        let hour = ReminderWheel.minutesPerHour
        func hoursBelow(_ minute: Int) -> Int { Int((Double(minute) / Double(hour)).rounded(.down)) }
        return to > from
            ? hoursBelow(to) > hoursBelow(from)
            : hoursBelow(to - 1) < hoursBelow(from - 1)
    }
}
