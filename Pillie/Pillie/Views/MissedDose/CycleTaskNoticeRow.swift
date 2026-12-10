import SwiftUI

/// The cycle card's one slot above the hero (board 5): the white note while a question is on,
/// the quiet row after an answer or a late log, nothing otherwise.
struct CycleTaskNoticeRow: View {
    let shown: CycleTaskNotice.Shown
    let answer: (CycleTaskQuestion, MissedDoseNote.Answer) -> Void

    @Environment(\.locale) private var locale
    @Environment(\.openMissedDosePage) private var openPage

    var body: some View {
        switch shown {
        case .nothing:
            EmptyView()
        case .question(let question):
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
        case .answered(let task, let dueDay):
            line(task.dueText(dueDay: dueDay, now: PillieClock.now, calendar: .current, locale: locale), task, dueDay)
        case .late(let task, let days, let dueDay):
            if let text = task.lateText(days: days, locale: locale) {
                line(text, task, dueDay)
            }
        }
    }

    private func line(_ text: String, _ task: CycleTask, _ dueDay: Date) -> some View {
        MissedDoseLine(text: text, label: task.pageLabel(due: dueDay)) { openPage($0, .card) }
    }
}
