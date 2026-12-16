import CoreGraphics

/// Where every piece of the History month sits for a fold progress between 0
/// (the month is open) and 1 (folded to one week). The numbers are the ENG-251
/// motion spec: the finger drives progress, and each position and opacity is
/// derived from it.
struct HistoryFoldGeometry: Equatable {
    static let rowHeight: CGFloat = 44
    static let rowSpacing: CGFloat = 10
    static let rowPitch = rowHeight + rowSpacing

    let weekCount: Int
    /// The week row that stays on screen when the month is folded.
    let stayIndex: Int

    /// How far the day card moves, one point per point of finger.
    var travel: CGFloat {
        Self.rowPitch * CGFloat(max(weekCount - 1, 0))
    }

    /// How far the week rows move up together, so the staying row ends under the weekday letters.
    var weeksLift: CGFloat {
        Self.rowPitch * CGFloat(min(max(stayIndex, 0), max(weekCount - 1, 0)))
    }

    var monthHeight: CGFloat {
        guard weekCount > 0 else { return 0 }
        return CGFloat(weekCount) * Self.rowHeight + CGFloat(weekCount - 1) * Self.rowSpacing
    }

    /// The height of the week rows left showing above the grabber.
    func viewportHeight(at progress: CGFloat) -> CGFloat {
        monthHeight - travel * Self.clamped(progress)
    }

    /// Weeks under the staying one are gone before the grabber and the day card pass over them.
    static func weeksBelowOpacity(at progress: CGFloat) -> Double {
        1 - ramp(progress, from: 0.05, to: 0.40)
    }

    static func listOpacity(at progress: CGFloat) -> Double {
        ramp(progress, from: 0.15, to: 0.65)
    }

    /// The neighbouring month's days in a week that crosses a month edge, riding
    /// in with the staying row. They are whole as the fold lands.
    static func arrivingDaysOpacity(at progress: CGFloat) -> Double {
        ramp(progress, from: 0.3, to: 1)
    }

    static func clamped(_ progress: CGFloat) -> CGFloat {
        min(max(progress, 0), 1)
    }

    private static func ramp(_ progress: CGFloat, from start: CGFloat, to end: CGFloat) -> Double {
        Double(clamped((progress - start) / (end - start)))
    }
}

/// Which state a released fold settles to.
enum HistoryFoldRelease {
    /// A flick faster than this, in points a second, decides the direction.
    static let flickSpeed: CGFloat = 500
    /// With Reduce Motion nothing tracks the finger; a pull this long switches state.
    static let reduceMotionPull: CGFloat = 24

    /// `upwardVelocity` is positive for a pull up, which folds.
    static func settlesFolded(progress: CGFloat, upwardVelocity: CGFloat) -> Bool {
        if upwardVelocity > flickSpeed { return true }
        if upwardVelocity < -flickSpeed { return false }
        return progress >= 0.5
    }
}
