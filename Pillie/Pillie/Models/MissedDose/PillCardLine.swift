import Foundation

/// The one line under the pill card's header. Three features want that slot, so the order is
/// here rather than in the card, where a fourth would quietly reorder it (ENG-322, board 3A).
///
/// Today's late dose comes first, because it is the dose she is standing in. Then the pills
/// she just said she missed. A new pack that was never started comes last: it has its own
/// white note right below, so the line is the least of what the card says about it.
enum PillCardLine: Equatable {
    case late(MissedDoseLateLine)
    case missed(PillMissedLineContent)
    case newPackNotStarted(due: Date)

    static func resolve(
        late: MissedDoseLateLine?,
        missed: PillMissedLineContent?,
        newPackDueDayNotStarted: Date?
    ) -> PillCardLine? {
        if let late { return .late(late) }
        if let missed { return .missed(missed) }
        if let due = newPackDueDayNotStarted { return .newPackNotStarted(due: due) }
        return nil
    }

    /// True while the slot says something about the pills with no check-in, so the header
    /// drops its own "Pill N not checked in yesterday" subtitle.
    var coversMissedPills: Bool {
        if case .missed = self { true } else { false }
    }
}
