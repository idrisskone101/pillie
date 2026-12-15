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
    /// A dashed cycle step she tapped, so that task's question is back in the slot (board 5H).
    @State private var askedCycleDay: Int?
    /// The day she last answered "Not" and when. `MissedDoseAnswer` keeps no time, and the row
    /// is a reaction to what she just did, so it lives no longer than this run of the app.
    @State private var answeredNot: (day: Date, at: Date)?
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
            reminderTime: store.reminderClock.current,
            moment: LiveMoment(today: today, now: PillieClock.now)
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
        let notice = notice(cycleDay: cycleDay, today: today)
        // A cycle waiting to start has no late dose of its own, the same as the pill's next pack.
        let waitsForNewCycle = if case .newCycleDue = progress.state { true } else { false }
        let lateLine = waitsForNewCycle ? nil : MissedDoseLateLine.resolve(
            standing: standing,
            checkIn: store.checkIn(on: today),
            reminder: store.reminderClock.reminder(on: today),
            grace: .current,
            now: PillieClock.now
        )
        let question: CycleTaskQuestion? = if case .question(let question) = notice.shown { question } else { nil }
        CountdownCard(
            progress: progress,
            reminderTime: reminderTime(for: progress, today: today),
            dueTag: dueTag,
            logArrival: logArrival,
            wash: wash,
            take: take,
            onTake: onTake,
            onExplainLate: lateExplainer.map { built in { explainer = built } },
            notice: question.map { question in
                AnyView(CycleTaskQuestionNote(question: question, answer: answer))
            },
            askableCycleDays: notice.askableCycleDays,
            onAskCycleDay: ask(cycleDay:),
            hidesAction: notice.hidesCardAction,
            chip: MissedDoseChip.cycle(notice.shown, late: lateLine, method: method)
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
                if MissedDoseSwitch.isOn {
                    Button {
                        DispatchQueue.main.asyncAfter(deadline: .now() + GrowingSurfaceMotion.afterMenuCloses) {
                            openMissedDosePage(method.missedDosePageLabel)
                        }
                    } label: {
                        Label {
                            Text(PillieLocalization.string(method.cameOffMenuKey, locale: locale))
                        } icon: {
                            Image(method == .patch ? "PillieIcons/patch" : "PillieIcons/ring")
                        }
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

    /// The time the tag names. A reminder time changed in Settings starts with a later
    /// dose day, so a late task names when its window closes (tomorrow's reminder) and
    /// a coming task names its own day's reminder.
    private func reminderTime(for progress: HomeCountdownProgress, today: Date) -> String {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today
        let day: Date = if case .late = progress.state { tomorrow } else { progress.nextTaskDate ?? today }
        let time = store.reminderClock.time(on: day)
        return SettingsPresentation.time(hour: time.hour, minute: time.minute, locale: locale)
    }

    /// Board 5's slot, built from what the store knows about this cycle's task days. Silent
    /// while the switch is off, so nothing of ENG-312's reaches Release.
    private func notice(cycleDay: Int, today: Date) -> CycleTaskNotice {
        guard MissedDoseSwitch.isOn, let pack = store.activePack else { return .silent }
        let calendar = Calendar.current
        var days: [Int: CycleTaskDay] = [:]
        for day in CycleTaskQuestionRules.taskCycleDays(method: method) {
            guard let date = calendar.date(byAdding: .day, value: day - cycleDay, to: today) else { continue }
            days[day] = CycleTaskDay(
                reading: .init(store.statusForDate(date)),
                answer: store.missedDoseAnswer(on: date),
                caughtUpAt: store.caughtUpAt(on: date),
                answeredAt: answeredNot?.day == date ? answeredNot?.at : nil
            )
        }
        return CycleTaskNotice(
            method: method,
            liveCycleDay: cycleDay,
            // A cycle set up partway through starts the day she set it up; the anchor gives
            // day 1 for a cycle from before `startedAt` existed.
            knownFrom: pack.startedAt ?? calendar.date(byAdding: .day, value: 1 - cycleDay, to: today) ?? today,
            days: days,
            askedCycleDay: askedCycleDay,
            moment: LiveMoment(today: today, now: PillieClock.now, calendar: calendar)
        )
    }

    /// A tap on a dashed step. The slot changing because she tapped is a plain state change.
    private func ask(cycleDay: Int) {
        withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
            askedCycleDay = cycleDay
        }
    }

    private func answer(_ question: CycleTaskQuestion, _ reply: MissedDoseNote.Answer) {
        switch reply {
        case .yes:
            withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
                askedCycleDay = nil
                answeredNot = nil
                store.confirmCycleTaskDone(on: question.dueDay)
            }
        case .no:
            // The page grows first; the answer lands once it covers Home, out of sight.
            openMissedDosePage(question.pageLabel) {
                askedCycleDay = nil
                answeredNot = (question.dueDay, PillieClock.now)
                store.recordMissedDoseAnswer(.saidMissed, on: question.dueDay)
            }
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
