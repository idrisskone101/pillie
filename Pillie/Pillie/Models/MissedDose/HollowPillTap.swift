import Foundation

/// What a tap on a hollow pill in the live pack does (boards 3B and 3C).
enum HollowPillTap: Equatable, Sendable {
    /// She answered "Missed it": the page opens for that pill.
    case openPage(number: Int, day: Date)
    /// The question went with no answer: it comes back inside the card.
    case askAgain(PillQuestionRun)
}
