//
//  HomePackCard.swift
//  Pillie
//

import SwiftUI

/// Home's pill pack. Logging today flips its mark, and PackCard pops the tile, wherever the log came from.
struct HomePackCard: View {
    /// A log made while Home is covered or in the background waits here, so its pop plays once Home is seen.
    let holdsTodayLog: Bool
    var take: HomeTakeAction?
    var dueTag: HomeDueTag = .due
    var onTake: (HomeTakeAction) -> Void = { _ in }

    @Environment(PillStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showsNewPackConfirmation = false
    @State private var showsPackSheet = false
    @State private var pickedPack: PackChoice?
    @State private var showsResetConfirmation = false
    @State private var heldTaken: Bool?
    @State private var correctionTarget: HistoryEditableDay?
    @State private var explainer: DoseWindowExplainer?
    private let homeFeedback = HomeActionInteractionFeedback()

    var body: some View {
        let _ = store.protocolChangeVersion
        let _ = store.dayRecordsRevision
        let _ = store.civilDay
        let pack = store.pack
        let today = store.today
        // New pack day: the card already shows the next pack, and its button starts it (ENG-256).
        let progress = take == .startPackAndTake
            ? HomePackProgress(regimen: pack.regimen, elapsedDays: 0, isTodayTaken: false, today: today, now: PillieClock.now, calendar: .current)
            : HomePackProgress.live(store: store, isTodayTaken: heldTaken ?? store.isTodayTaken, now: PillieClock.now)
        let elapsedDays = progress.elapsedDays
        let reminderTime = SettingsPresentation.time(
            hour: store.reminderHour,
            minute: store.reminderMinute,
            locale: locale
        )
        let showsTag = switch progress.status {
        case .pill, .firstPill, .lastHormonePill: true
        default: false
        }
        let takeInHeader = dynamicTypeSize.isAccessibilitySize
        let lateExplainer: DoseWindowExplainer? = if case .late = progress.status {
            DoseWindowExplainer(
                subject: .pill(number: pack.regimen.day(atIndex: elapsedDays).number),
                day: today,
                reminderHour: store.reminderHour,
                reminderMinute: store.reminderMinute,
                calendar: .current
            )
        } else {
            nil
        }
        PackCard(
            regimen: progress.regimen,
            dayOneWeekday: progress.dayOneWeekday,
            todayIndex: progress.todayIndex,
            marks: progress.marks,
            onSelectMissedDay: { index in
                correctionTarget = editableDay(atIndex: index, elapsedDays: elapsedDays, today: today)
            }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                HomePackHeader(
                    title: progress.title(locale: locale),
                    line: showsTag
                        ? .tag(dueTag, time: reminderTime)
                        : .subtitle(progress.subtitle(reminderTime: reminderTime, locale: locale)),
                    onExplainLate: lateExplainer.map { built in { explainer = built } },
                    onChangeType: { showsPackSheet = true },
                    onStartNew: { showsNewPackConfirmation = true }
                )
                if takeInHeader, let take {
                    HomeTakeFooter(action: take, label: takeLabel(take, progress: progress), onTake: onTake)
                }
            }
        } footer: {
            if !takeInHeader, let take {
                HomeTakeFooter(action: take, label: takeLabel(take, progress: progress), onTake: onTake)
            }
        }
        .sheet(isPresented: $showsPackSheet, onDismiss: {
            showsResetConfirmation = pickedPack != nil
        }) {
            PackTypeSheet(current: PackChoice(pack.regimen)) { pickedPack = $0 }
        }
        .sheet(item: $explainer) { DoseWindowExplainerSheet(explainer: $0) }
        .sheet(item: $correctionTarget) { target in
            HistoryDayCorrectionSheet(day: target) { outcome in
                guard store.correctPastDay(on: target.date, to: outcome) else { return }
                InteractionFeedback.live.perform(.meaningfulCommit)
            }
        }
        .onChange(of: holdsTodayLog || scenePhase != .active, initial: true) { _, holds in
            heldTaken = holds ? store.isTodayTaken : nil
        }
        .alert(startNewConfirmation.title, isPresented: $showsNewPackConfirmation) {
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
        .alert(resetConfirmation.title, isPresented: $showsResetConfirmation) {
            Button(resetConfirmation.cancelTitle, role: .cancel) { pickedPack = nil }
            Button(resetConfirmation.confirmTitle, role: .destructive) { startOver() }
        } message: {
            Text(resetConfirmation.body)
        }
    }

    private func date(ofIndex index: Int, elapsedDays: Int, today: Date) -> Date? {
        Calendar.current.date(byAdding: .day, value: index - elapsedDays, to: today)
    }

    private func editableDay(atIndex index: Int, elapsedDays: Int, today: Date) -> HistoryEditableDay? {
        guard let day = date(ofIndex: index, elapsedDays: elapsedDays, today: today),
              let snapshot = store.scheduleSnapshot(for: day) else { return nil }
        return HistoryEditableDay(snapshot: snapshot, relation: .past)
    }

    private func takeLabel(_ take: HomeTakeAction, progress: HomePackProgress) -> String {
        guard take != .undo else {
            return PillieLocalization.string("today.action.undo_complete", locale: locale)
        }
        let day = progress.regimen.day(atIndex: min(progress.elapsedDays, progress.regimen.totalDays - 1))
        if day.kind == .sugarPill {
            return PillieLocalization.formatted(
                "home.pack.take_sugar_pill", locale: locale, arguments: day.number - progress.regimen.activeDays
            )
        }
        return PillieLocalization.formatted("home.pack.take_pill", locale: locale, arguments: day.pillNumber ?? day.number)
    }

    /// The same reset Settings runs when the schedule changes: history clears and the new pack starts at pill 1 today.
    private var resetConfirmation: ScheduleCriticalSettingChange.Confirmation {
        ScheduleCriticalSettingChange.confirmation(cycleDay: 1, locale: locale)
    }

    private func startOver() {
        guard let choice = pickedPack else { return }
        pickedPack = nil
        let feedbackResponse = homeFeedback.commitNewPackOrCycle(
            accessibilityReduceMotion: accessibilityReduceMotion
        )
        withAnimation(feedbackResponse.motionProfile.animation) {
            store.resetAndStartFresh(
                method: .pill,
                regimen: choice.preset,
                customRegimen: choice.preset == .custom ? choice.regimen : nil,
                cycleDay: 1,
                anchorDay: store.anchorDay(for: nil)
            )
        }
        ProductAnalyticsTelemetry.live.protocolChangeSaved()
        StreakChangeReport.record(store, reason: .packChange)
    }

    private var startNewConfirmation: CycleNounPresentation.StartNewConfirmation {
        CycleNounPresentation.startNewConfirmation(for: store.pack.method, locale: locale)
    }
}

struct HomePackHeader: View {
    enum Line: Equatable {
        case tag(HomeDueTag, time: String)
        case subtitle(String)
    }

    let title: String
    let line: Line
    let onExplainLate: (() -> Void)?
    let onChangeType: () -> Void
    let onStartNew: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.packCardSurface) private var surface

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.pillie(22, weight: .bold))
                    .tracking(-0.22)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityAddTraits(.isHeader)
                switch line {
                case let .tag(tag, time):
                    HomeDueTagView(tag: tag, time: time)
                        .padding(.top, 7)
                        .padding(.bottom, 4)
                case .subtitle(let subtitle):
                    HStack(spacing: 6) {
                        Text(subtitle)
                            .font(.pillie(15, weight: .semibold))
                            .foregroundStyle(surface.palette?.subtitle ?? PillieTheme.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        if let onExplainLate {
                            LateInfoButton(action: onExplainLate)
                                .accessibilityIdentifier("homePackLateInfo")
                        }
                    }
                }
            }
            .contentTransition(.opacity)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)

            Menu {
                Button(action: onChangeType) {
                    Label {
                        Text(PillieLocalization.string("home.pack.change_type", locale: locale))
                    } icon: {
                        Image("PillieIcons/pill")
                    }
                }
                .accessibilityIdentifier("homePackChangeType")
                Button(action: onStartNew) {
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
            .accessibilityLabel(PillieLocalization.string("home.pack.options", locale: locale))
            .accessibilityIdentifier("homePackOptions")
        }
    }
}

/// The white tag with the time: the one white thing on the coral card (board "time B").
private struct HomeDueTagView: View {
    let tag: HomeDueTag
    let time: String

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            PillieIcon(tag == .firstReminder ? .bell : .clock, tone: .ink, size: 16)
                .dynamicTypeSize(.large)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
            text
                .font(.pillie(16, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 6)
        .padding(.leading, 9)
        .padding(.trailing, 13)
        .background(CappedCapsule(maxRadius: 28).fill(.white))
        .padding(.leading, -2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("homePackDueTag")
        .onAppear {
            if tag == .firstReminder { ProductAnalyticsTelemetry.live.firstReminderStateShown() }
        }
    }

    /// The time keeps its words together, so a long tag wraps after "Due" (ENG-253).
    private var unbrokenTime: String {
        time.replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    private var text: Text {
        switch tag {
        case .due:
            Text(PillieLocalization.formatted("home.countdown.chip.due", locale: locale, arguments: unbrokenTime))
        case .dueToday:
            Text(PillieLocalization.string("home.pack.tag.due_today", locale: locale))
        case .firstReminder:
            Text("\(PillieLocalization.string("today.first_reminder.card", locale: locale)) \(unbrokenTime)")
        }
    }
}

/// The menu's clear glass circle with the set's `more` (ENG-254, "A2 · Liquid glass").
private struct HomePackMenuLabel: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        PillieIcon(.more, tone: .ink, size: 20)
            .frame(width: 36, height: 36)
            .modifier(ClearGlassCircle(reduceTransparency: reduceTransparency))
            .contentShape(Circle())
            .dynamicTypeSize(.large)
    }
}

private struct ClearGlassCircle: ViewModifier {
    let reduceTransparency: Bool

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(Circle().fill(.white.opacity(0.5)))
        } else if #available(iOS 26.0, *) {
            content.glassEffect(.clear, in: Circle())
        } else {
            content.background(Circle().fill(.white.opacity(0.5)))
        }
    }
}

/// The dark "Take pill N" button under the pack, or the undo line once taken.
struct HomeTakeFooter: View {
    let action: HomeTakeAction
    let label: String
    let onTake: (HomeTakeAction) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.packCardSurface) private var surface

    var body: some View {
        Group {
            if action == .undo {
                Button { onTake(action) } label: {
                    Text(label)
                        .font(.pillie(15, weight: .semibold))
                        .foregroundStyle(surface.palette?.subtitle ?? PillieTheme.textPrimary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("homeUndoButton")
            } else {
                Button { onTake(action) } label: {
                    HStack(spacing: 10) {
                        // At the accessibility sizes the label takes the full width (ENG-253).
                        if !dynamicTypeSize.isAccessibilitySize {
                            PillieIcon(.check, tone: .white, size: 22)
                                .dynamicTypeSize(.large)
                        }
                        Text(label)
                            .font(.pillie(17, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(CappedCapsule(maxRadius: 28).fill(PillieTheme.dark))
                    .contentShape(CappedCapsule(maxRadius: 28))
                }
                .buttonStyle(HomeTakeButtonStyle())
                .accessibilityIdentifier("homeTakeButton")
            }
        }
        .transition(.opacity)
        .id(action == .undo)
    }
}

private struct HomeTakeButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// A capsule while it is one line tall; taller, its corners stop at `maxRadius`.
private struct CappedCapsule: Shape {
    let maxRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: min(rect.height / 2, maxRadius), style: .continuous).path(in: rect)
    }
}

#Preview {
    HomePackCard(holdsTodayLog: false)
        .padding()
        .background(PillieTheme.bg)
        .environment(PillStore.previewStore())
}
