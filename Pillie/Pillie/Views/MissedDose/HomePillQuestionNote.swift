import SwiftUI

/// Boards 1 and 4: the pill card's white note under the header. Asks about the newest run of
/// pills with no check-in, or about a new pack that was due (`PillStore.pillQuestion`), and
/// acts on the answer. Shows nothing for `.none`: the switch off, a patch or ring routine, or
/// nothing to ask.
struct HomePillQuestionNote: View {
    let question: PillQuestion
    /// Called after the store work, so the card can clear a tapped-again pill and hold the
    /// line the answer leaves (ENG-322). Only a pill run reports; a new pack has no run.
    var onAnswer: (PillQuestionRun, MissedDoseNote.Answer) -> Void = { _, _ in }

    @Environment(PillStore.self) private var store
    @Environment(\.locale) private var locale
    @Environment(\.packCardSurface) private var surface
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openMissedDosePage) private var openMissedDosePage

    var body: some View {
        Group {
            switch question {
            case .pills(let run):
                let content = PillQuestionNoteContent(run: run, now: PillieClock.now, calendar: .current, locale: locale)
                MissedDoseNote(tint: tint, doses: content.doses, question: content.question, yes: content.yes, no: content.no) { answer in
                    self.answer(answer, run: run, label: content.pageLabel)
                }
                // A new run is a new note, so its buttons answer again.
                .id(run)
                .transition(.opacity)
            case .newPack(let dueDay):
                let content = NewPackNoteContent(dueDay: dueDay, now: PillieClock.now, calendar: .current, locale: locale)
                // One dashed pill: the question is about pill 1 (4E).
                MissedDoseNote(tint: tint, doses: 1, question: content.question, yes: content.yes, no: content.no) { answer in
                    self.answer(answer, dueDay: dueDay, label: content.pageLabel)
                }
                .transition(.opacity)
            case .none:
                EmptyView()
            }
        }
        .animation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: reduceMotion), value: question)
    }

    private var tint: MissedDoseNote.Tint {
        switch surface.fill {
        case PillieTheme.lateAmber: .amber
        case PillieTheme.breakLavender: .lavender
        default: .coral
        }
    }

    private func answer(_ answer: MissedDoseNote.Answer, run: PillQuestionRun, label: MissedDosePageLabel) {
        switch answer {
        case .yes:
            // The pill fills and the card closes up on the Commit spring (1D).
            withAnimation(PillieMotion.animation(for: .commitSpring, accessibilityReduceMotion: reduceMotion)) {
                store.answerPillQuestion(tookThem: run)
            }
            InteractionFeedback.live.perform(.meaningfulCommit)
        case .no:
            // The page grows first; the miss is written once it covers Home, so the card's
            // relayout is not on the page's first frames.
            openMissedDosePage(label) {
                store.answerPillQuestion(missed: run)
                onAnswer(run, answer)
            }
            return
        }
        onAnswer(run, answer)
    }

    private func answer(_ answer: MissedDoseNote.Answer, dueDay: Date, label: MissedDosePageLabel) {
        switch answer {
        case .yes:
            // The pack moves back to its due day and the card closes up on the Commit spring (4F).
            withAnimation(PillieMotion.animation(for: .commitSpring, accessibilityReduceMotion: reduceMotion)) {
                store.answerNewPackQuestion(startedOn: dueDay)
            }
            InteractionFeedback.live.perform(.meaningfulCommit)
        case .no:
            openMissedDosePage(label) {
                store.answerNewPackQuestion(notStartedOn: dueDay)
            }
        }
    }
}
