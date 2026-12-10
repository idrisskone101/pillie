import Foundation

/// What she told Pillie about a dose day with no check-in. Kept on the day record, on the
/// phone only, and never sent anywhere: no analytics reads it.
enum MissedDoseAnswer: String, Codable, Hashable, Sendable {
    /// Never asked, or asked and not answered. Every day from before ENG-313 reads this.
    case none
    case saidTaken
    case saidMissed
}

extension PillDay {
    var missedDoseAnswer: MissedDoseAnswer {
        get { missedDoseAnswerRaw.flatMap(MissedDoseAnswer.init(rawValue:)) ?? .none }
        set { missedDoseAnswerRaw = newValue == .none ? nil : newValue.rawValue }
    }
}
