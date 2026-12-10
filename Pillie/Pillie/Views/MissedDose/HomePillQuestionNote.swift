import SwiftUI

/// Board 1: the pill card's white note under the header. Asks about the newest run of pills
/// with no check-in (`PillStore.pillQuestion`) and acts on the answer. Shows nothing for
/// `.none` (the switch off, a patch or ring routine, nothing to ask) or a new pack question.
struct HomePillQuestionNote: View {
    let question: PillQuestion

    @Environment(PillStore.self) private var store
    @Environment(\.locale) private var locale
    @Environment(\.packCardSurface) private var surface
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openMissedDosePage) private var openMissedDosePage

    var body: some View {
        Group {
            if case .pills(let run) = question {
                let content = PillQuestionNoteContent(run: run, now: PillieClock.now, calendar: .current, locale: locale)
                MissedDoseNote(tint: tint, doses: content.doses, question: content.question, yes: content.yes, no: content.no) { answer in
                    self.answer(answer, run: run, label: content.pageLabel)
                }
                // A new run is a new note, so its buttons answer again.
                .id(run)
                .transition(.opacity)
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
            store.answerPillQuestion(missed: run)
            openMissedDosePage(label)
        }
    }
}
