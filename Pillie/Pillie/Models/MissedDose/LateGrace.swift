import Foundation

/// How long after its reminder a dose still reads as on time. Three hours is the earliest
/// number on the pages Pillie links, and it is the same for every pill, patch and ring task
/// (board 4 · Late check-ins, ENG-319).
struct LateGrace: Equatable, Sendable {
    let hours: Int

    /// Late starts at the reminder, the way it did before the missed dose notice.
    static let off = LateGrace(hours: 0)
    static let threeHours = LateGrace(hours: 3)

    /// What the app runs on. Release keeps today's card until `MissedDoseSwitch` is on.
    static var current: LateGrace { MissedDoseSwitch.isOn ? .threeHours : .off }

    /// Real elapsed seconds, so a DST change inside the window cannot shorten it.
    var interval: TimeInterval { TimeInterval(hours) * 3600 }
}
