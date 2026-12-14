import SwiftUI

/// The cycle card's white note while a question is on (board 5). Once it is answered, or a
/// task is logged late, the card's ink chip says so instead (`MissedDoseChip`).
struct CycleTaskQuestionNote: View {
    let question: CycleTaskQuestion
    let answer: (CycleTaskQuestion, MissedDoseNote.Answer) -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        MissedDoseNote(
            tint: .amber,
            doses: 1,
            question: question.text(calendar: .current, locale: locale),
            yes: question.yes(calendar: .current, locale: locale),
            no: question.no(calendar: .current, locale: locale),
            answer: { answer(question, $0) }
        )
        // A swapped question is a new note, so its one-tap state starts over.
        .id(question.dueDay)
    }
}
