//
//  HomeCountdownCard.swift
//  Pillie
//

import SwiftUI

/// Home's patch and ring card. Its button and dish log through Home; the card follows the store.
struct HomeCountdownCard: View {
    let method: RoutineDialMethod
    /// A log made while Home is covered or in the background waits here, so the logged state lands in view.
    let holdsTodayLog: Bool
    var logArrival = PackCardLogArrival.pops
    /// The check-in's wash, used once the card is done (ENG-266).
    var wash: PackCardWash?
    var take: HomeTakeAction?
    var dueTag: HomeDueTag = .due
    var onTake: (HomeTakeAction) -> Void = { _ in }

    @Environment(PillStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openMissedDosePage) private var openMissedDosePage
    @State private var held: Held?
    @State private var showsNewCycleConfirmation = false
    @State private var explainer: DoseWindowExplainer?
    private let homeFeedback = HomeActionInteractionFeedback()

    var body: some View {
        let _ = store.protocolChangeVersion
        let _ = store.dayRecordsRevision
        let _ = store.civilDay
        let today = store.today
        let cycleDay = store.pack.elapsedCycleDays(on: today) + 1
        let live = held ?? Held(taken: store.isTodayTaken, misses: misses(before: cycleDay, today: today))
        let standing = store.doseStanding(on: today)
        let progress = HomeCountdownProgress(
            method: method,
            cycleDay: cycleDay,
            isTodayTaken: live.taken,
            standing: standing,
            misses: live.misses,
            reminderHour: store.reminderHour,
            reminderMinute: store.reminderMinute,
            today: today,
            now: PillieClock.now,
            calendar: .current
        )
        let lateExplainer: DoseWindowExplainer? = if case .late = progress.state {
            DoseWindowExplainer(
                subject: method == .patch ? .patch : .ring,
                day: today,
                reminderHour: store.reminderHour,
                reminderMinute: store.reminderMinute,
                calendar: .current
            )
        } else {
            nil
        }
        let lateLine = MissedDoseLateLine.resolve(
            standing: standing,
            checkIn: store.checkIn(on: today),
            grace: .current,
            now: PillieClock.now
        )
        CountdownCard(
            progress: progress,
            reminderTime: SettingsPresentation.time(
                hour: store.reminderHour,
                minute: store.reminderMinute,
                locale: locale
            ),
            dueTag: dueTag,
            logArrival: logArrival,
            wash: wash,
            take: take,
            onTake: onTake,
            onExplainLate: lateExplainer.map { built in { explainer = built } },
            lateLine: lateLine.map { line in
                MissedDoseLine(
                    text: line.text(locale: locale),
                    label: method == .patch ? .yourPatch : .yourRing,
                    open: openMissedDosePage
                )
            }
        ) {
            Menu {
                Button {
                    showsNewCycleConfirmation = true
                } label: {
                    Label {
                        Text(PillieLocalization.string("today.pack.start_new.confirm", locale: locale))
                    } icon: {
                        Image("PillieIcons/refresh")
                    }
                }
            } label: {
                HomePackMenuLabel()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PillieLocalization.string("home.countdown.options", locale: locale))
            .accessibilityIdentifier("homeCountdownOptions")
        }
        .sheet(item: $explainer) { DoseWindowExplainerSheet(explainer: $0) }
        .onChange(of: holdsTodayLog || scenePhase != .active, initial: true) { _, holds in
            let cycleDay = store.pack.elapsedCycleDays(on: store.today) + 1
            guard holds else {
                // The log lands in view: the card changes colour and the check pops in.
                // Under the shake screen the card is simply in its new layout; the way back has its own motion.
                withAnimation(logArrival == .pops ? PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion) : nil) {
                    held = nil
                }
                return
            }
            held = Held(taken: store.isTodayTaken, misses: misses(before: cycleDay, today: store.today))
        }
        .alert(startNewConfirmation.title, isPresented: $showsNewCycleConfirmation) {
            Button(PillieLocalization.string("today.pack.start_new.confirm", locale: locale)) {
                let feedbackResponse = homeFeedback.commitNewPackOrCycle(
                    accessibilityReduceMotion: accessibilityReduceMotion
                )
                withAnimation(feedbackResponse.motionProfile.animation) {
                    store.startNewPack()
                }
            }
            Button(PillieLocalization.string("global.action.cancel", locale: locale), role: .cancel) {}
        } message: {
            Text(startNewConfirmation.body)
        }
    }

    /// Tasks before today that the store reads as missed, and whether each was logged late.
    private func misses(before cycleDay: Int, today: Date) -> [Int: HomeCountdownProgress.Miss] {
        let calendar = Calendar.current
        var misses: [Int: HomeCountdownProgress.Miss] = [:]
        for day in HomeCountdownProgress.taskDays(for: method) where day < cycleDay {
            guard let date = calendar.date(byAdding: .day, value: day - cycleDay, to: today),
                  store.statusForDate(date) == .missed else { continue }
            misses[day] = store.caughtUpAt(on: date).map { .caughtUp(onLiveDay: store.isOnLiveDay($0)) } ?? .pending
        }
        return misses
    }

    private var startNewConfirmation: CycleNounPresentation.StartNewConfirmation {
        CycleNounPresentation.startNewConfirmation(for: method.contraceptiveMethod, locale: locale)
    }
}

/// What the card shows while a log waits behind the Shake cover or the background.
private struct Held: Equatable {
    let taken: Bool
    let misses: [Int: HomeCountdownProgress.Miss]
}
