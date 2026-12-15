//
//  HomePackCard.swift
//  Pillie
//

import SwiftUI

/// Home's pill pack. Logging today flips its mark, and PackCard pops the tile, wherever the log came from.
struct HomePackCard: View {
    /// A log made while Home is covered or in the background waits here, so its pop plays once Home is seen.
    let holdsTodayLog: Bool
    var logArrival = PackCardLogArrival.pops
    var take: HomeTakeAction?
    var dueTag: HomeDueTag = .due
    var onTake: (HomeTakeAction) -> Void = { _ in }

    @Environment(PillStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openMissedDosePage) private var openMissedDosePage
    @State private var showsNewPackConfirmation = false
    @State private var showsPackSheet = false
    @State private var pickedPack: PackChoice?
    @State private var showsResetConfirmation = false
    @State private var heldTaken: Bool?
    @State private var explainer: DoseWindowExplainer?
    /// The run she last answered "Missed it" and when. `MissedDoseAnswer` keeps no time, and
    /// the line is a reaction to what she just did, so it lives no longer than this run of
    /// the app (ENG-321 made the same call for the cycle card's row).
    @State private var answeredMissed: (run: PillQuestionRun, at: Date)?
    /// A hollow pill she tapped, so that pill's question is back inside the card (board 3C).
    @State private var askedDay: Date?
    private let homeFeedback = HomeActionInteractionFeedback()

    var body: some View {
        let _ = store.protocolChangeVersion
        let _ = store.dayRecordsRevision
        let _ = store.civilDay
        let pack = store.pack
        let today = store.today
        // New pack day: the card already shows the next pack, and its button starts it (ENG-256).
        // While the question asks whether that pack was started, the button is away and the
        // card keeps drawing it (ENG-320, 4E).
        // A pack that was due keeps its day one on the due day, so the ring sits where the
        // pack should have started.
        let dayOne = store.newPackQuestionDueDay ?? today
        let showsNextPack = take == .startPackAndTake || store.asksAboutNewPack
        let progress = showsNextPack
            ? HomePackProgress(regimen: pack.regimen, elapsedDays: 0, isTodayTaken: false, moment: LiveMoment(today: dayOne, now: PillieClock.now))
            : HomePackProgress.live(store: store, isTodayTaken: heldTaken ?? store.isTodayTaken, now: PillieClock.now)
        // A reminder time changed in Settings starts with a later dose day, so each line
        // names the time of the day it speaks of: a late pill's line names when its window
        // closes, which is tomorrow's reminder.
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today
        let nextReminderTime = reminderTime(on: tomorrow)
        let isLate = if case .late = progress.status { true } else { false }
        let lineTime = isLate ? nextReminderTime : reminderTime(on: today)
        let takeInHeader = dynamicTypeSize.isAccessibilitySize
        // The hollow look and what its tiles do are read together, so a tile is a button
        // exactly when it is drawn hollow (board 3B).
        let hollowTaps = showsNextPack ? [:] : store.hollowPillTaps
        let askedRun = askedRun(in: hollowTaps)
        // The button's words, or on the taken card the note beside Undo.
        let takeText = take.map { takeLabel($0, progress: progress, reminderTime: nextReminderTime) }
        // Today's pill takes itself, as the button under the pack does, and says so in the same words.
        let takeTile = take.flatMap { action in action.tileIndex(in: progress.layout).map { (index: $0, action: action) } }
        let takeHint = takeTile.flatMap { tile in takeText.map { [tile.index: $0] } } ?? [:]
        PackCard(
            layout: progress.layout,
            dayOneWeekday: progress.dayOneWeekday,
            // Hollow pills are past days, so today's index is never among them.
            taps: .days(hints: hollowHints(hollowTaps, asking: askedRun).merging(takeHint) { $1 }) { index in
                if let takeTile, index == takeTile.index { onTake(takeTile.action) } else { hollowTaps[index].map(tapHollow) }
            },
            logArrival: logArrival
        ) {
            // A question opens when a dose's window closes, so the header looks again each minute.
            TimelineView(.everyMinute) { _ in
                let question = askedRun.map(PillQuestion.pills) ?? store.pillQuestion
                let asksAboutPills = if case .pills = question { true } else { false }
                // The chip counts the hours and leaves at midnight on its own, because this
                // reads the clock again each minute. The next pack has no late dose of its own.
                let lateLine = showsNextPack ? nil : MissedDoseLateLine.resolve(
                    standing: store.doseStanding(on: today),
                    checkIn: store.checkIn(on: today),
                    reminder: store.reminderClock.reminder(on: today),
                    grace: .current,
                    now: PillieClock.now
                )
                let line = PillCardLine.resolve(
                    late: lateLine,
                    missed: missedLine,
                    newPackDueDayNotStarted: store.newPackDueDayNotStarted
                )
                let chip = MissedDoseChip.pill(line)
                let takenAt = store.takenAt(on: today)
                let shown = progress.covering(missedPills: asksAboutPills || line?.coversMissedPills == true)
                VStack(alignment: .leading, spacing: 16) {
                    HomePackHeader(
                        title: shown.title(locale: locale),
                        line: chip.map(HomePackHeader.Line.chip) ?? shown.line(
                            dueTag: newPackTag(question) ?? dueTag,
                            reminderTime: lineTime,
                            takenTime: takenAt.map(takenTime),
                            takenYesterday: takenAt.map(shown.wasYesterday) ?? false,
                            locale: locale
                        ),
                        onExplainLate: lateExplainer(shown, pack: pack).map { built in { explainer = built } },
                        onChangeType: { showsPackSheet = true },
                        onStartNew: { showsNewPackConfirmation = true }
                    )
                    HomePillQuestionNote(question: question) { run, reply in
                        answered(run: run, reply, tapped: askedRun != nil)
                    }
                    if takeInHeader, let take, let takeText, take != .undo {
                        HomeTakeFooter(action: take, label: takeText, onTake: onTake)
                    }
                }
            }
        } footer: {
            // The taken card's note and Undo stay under the pack at every text size.
            if let take, let takeText, !takeInHeader || take == .undo {
                HomeTakeFooter(action: take, label: takeText, onTake: onTake)
            }
        }
        .sheet(isPresented: $showsPackSheet, onDismiss: {
            showsResetConfirmation = pickedPack != nil
        }) {
            PackTypeSheet(current: PackChoice(pack.regimen)) { pickedPack = $0 }
        }
        .sheet(item: $explainer) { DoseWindowExplainerSheet(explainer: $0) }
        .onChange(of: holdsTodayLog || scenePhase != .active, initial: true) { _, holds in
            heldTaken = holds ? store.isTodayTaken : nil
        }
        // A question a tap brought back is hers to leave. It goes once today's pill is
        // checked in, and when she leaves the app.
        .onChange(of: store.isTodayTaken) { _, taken in
            if taken { askedDay = nil }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { askedDay = nil }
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

    // MARK: Board 3: after the answer

    /// "Pill 17 missed yesterday", for the rest of the day she answered or until she
    /// checks in today's pill (3A).
    private var missedLine: PillMissedLineContent? {
        guard let answeredMissed,
              PillMissedLineContent.shows(
                answeredAt: answeredMissed.at,
                now: PillieClock.now,
                isTodayTaken: heldTaken ?? store.isTodayTaken,
                calendar: .current
              ),
              store.saidMissed(answeredMissed.run)
        else { return nil }
        return PillMissedLineContent(
            run: answeredMissed.run, now: PillieClock.now, calendar: .current, locale: locale
        )
    }

    /// The question a tapped hollow pill brought back, while that day still asks one (3C).
    private func askedRun(in taps: [Int: HollowPillTap]) -> PillQuestionRun? {
        guard let askedDay else { return nil }
        for case .askAgain(let run) in taps.values where run.day == askedDay { return run }
        return nil
    }

    /// What VoiceOver reads after "Pill 17, Not checked in". The pill already being asked
    /// about is not a button, as a cycle step on show is not (ENG-321).
    private func hollowHints(_ taps: [Int: HollowPillTap], asking run: PillQuestionRun?) -> [Int: String] {
        taps.compactMapValues { tap in
            switch tap {
            case .openPage:
                PillieLocalization.string("missed_dose.line.where_to_check", locale: locale)
            case .askAgain(let asked):
                asked.day == run?.day ? nil : PillieLocalization.string("missed_dose.cycle.step.answer", locale: locale)
            }
        }
    }

    private func tapHollow(_ tap: HollowPillTap) {
        switch tap {
        case .openPage(let number, let day):
            openMissedDosePage(.pill(number: number, day: day))
        case .askAgain(let run):
            // The slot changing because she tapped is a plain state change.
            withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
                askedDay = run.day
            }
        }
    }

    /// `tapped` is true when the question came from a hollow pill she tapped. That is a
    /// pill she went looking for, so its answer leaves no line on the card: the hollow
    /// pill opens the page again.
    private func answered(run: PillQuestionRun, _ reply: MissedDoseNote.Answer, tapped: Bool) {
        withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
            askedDay = nil
            if reply == .no, !tapped {
                answeredMissed = (run: run, at: PillieClock.now)
            } else {
                answeredMissed = nil
            }
        }
    }

    /// The new pack question puts the day the pack was due where the due time sits (4E).
    private func newPackTag(_ question: PillQuestion) -> HomeDueTag? {
        guard case .newPack(let dueDay) = question else { return nil }
        let content = NewPackNoteContent(dueDay: dueDay, now: PillieClock.now, calendar: .current, locale: locale)
        return .wasDue(content.dueTag)
    }

    private func lateExplainer(_ progress: HomePackProgress, pack: PillPack) -> DoseWindowExplainer? {
        guard case .late = progress.status else { return nil }
        return DoseWindowExplainer(
            subject: .pill(number: pack.regimen.day(atIndex: progress.elapsedDays).number),
            day: store.today,
            clock: store.reminderClock
        )
    }

    private func takenTime(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return SettingsPresentation.time(hour: parts.hour ?? 0, minute: parts.minute ?? 0, locale: locale)
    }

    private func reminderTime(on day: Date) -> String {
        let time = store.reminderClock.time(on: day)
        return SettingsPresentation.time(hour: time.hour, minute: time.minute, locale: locale)
    }

    /// The button's words, or on the taken card the note beside Undo.
    private func takeLabel(_ take: HomeTakeAction, progress: HomePackProgress, reminderTime: String) -> String {
        guard take != .undo else {
            return progress.nextNote(reminderTime: reminderTime, locale: locale)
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
        /// A pill to take: the white tag with the time.
        case tag(HomeDueTag, time: String)
        /// Past the reminder: the amber "Late" tag beside the title, and this line with the i.
        case late(String)
        /// Taken is the one emphasised line (semibold, in the card's text colour).
        case subtitle(String, emphasized: Bool)
        /// The ink chip, in the tag's place, whatever the slot held (missed dose).
        case chip(MissedDoseChip)
    }

    let title: String
    let line: Line
    let onExplainLate: (() -> Void)?
    let onChangeType: () -> Void
    let onStartNew: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.packCardSurface) private var surface
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openMissedDosePage) private var openMissedDosePage

    private var isLate: Bool {
        if case .late = line { true } else { false }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: isLate ? 5 : 3) {
                HStack(spacing: 10) {
                    Text(title)
                        .font(.pillie(22, weight: .bold))
                        .pillieTracking(-0.22)
                        .foregroundStyle(PillieTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .accessibilityAddTraits(.isHeader)
                    if isLate {
                        HomeLateTag()
                            .transition(lineTransition)
                    }
                }
                lineView
                    // One height for the tag, the chip and a line of words, so the pack
                    // under the header never moves when the slot changes (board, "For the build").
                    .frame(minHeight: Self.lineHeight, alignment: .leading)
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
                if MissedDoseSwitch.isOn {
                    Divider()
                    // The board draws a question mark in a circle; the set has none, so the
                    // row takes the i, as the patch and ring menu takes its method's icon.
                    Button {
                        DispatchQueue.main.asyncAfter(deadline: .now() + GrowingSurfaceMotion.afterMenuCloses) {
                            openMissedDosePage(.yourPill)
                        }
                    } label: {
                        Label {
                            Text(PillieLocalization.string("missed_dose.menu.missed_or_late_pill", locale: locale))
                        } icon: {
                            Image("PillieIcons/info")
                        }
                    }
                    .accessibilityIdentifier("homePackWhereToCheck")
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

extension HomePackHeader {
    /// The white tag's height with its padding above and below (7 + 32 + 4).
    static let lineHeight: CGFloat = 43

    @ViewBuilder
    private var lineView: some View {
        // The tag and the chip are one view, so going late morphs one into the other.
        if let pill = pillFace {
            HStack(spacing: 8) {
                HomeHeaderPill(face: pill, card: .pack)
                    .fixedSize(horizontal: false, vertical: true)
                    .onAppear(perform: firstReminderShown)
                if case .chip = line, let onExplainLate {
                    HomePackInfoButton(action: onExplainLate)
                        .accessibilityIdentifier("homePackLateInfo")
                        .transition(.opacity)
                }
            }
            .padding(.top, 7)
            .padding(.bottom, 4)
        } else {
            wordsLine
                .transition(lineTransition)
        }
    }

    private var pillFace: HomeHeaderPill.Face? {
        switch line {
        case let .tag(tag, time): .tag(glyph: tag == .firstReminder ? .bell : .clock, text: tagText(tag, time: time))
        case .chip(let chip): .chip(chip)
        case .late, .subtitle: nil
        }
    }

    private func firstReminderShown() {
        if case .tag(.firstReminder, _) = line { ProductAnalyticsTelemetry.live.firstReminderStateShown() }
    }

    /// The time keeps its words together, so a long tag wraps after "Due" (ENG-253).
    private func tagText(_ tag: HomeDueTag, time: String) -> String {
        let unbrokenTime = time.replacingOccurrences(of: " ", with: "\u{00A0}")
        return switch tag {
        case .due: PillieLocalization.formatted("home.countdown.chip.due", locale: locale, arguments: unbrokenTime)
        case .dueToday: PillieLocalization.string("home.pack.tag.due_today", locale: locale)
        case .firstReminder: "\(PillieLocalization.string("today.first_reminder.card", locale: locale)) \(unbrokenTime)"
        case .wasDue(let day): day
        }
    }

    @ViewBuilder
    private var wordsLine: some View {
        switch line {
        case .tag, .chip:
            EmptyView()
        case .late(let text):
            HStack(spacing: 8) {
                Text(text)
                    .font(.pillie(15, weight: .medium))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let onExplainLate {
                    HomePackInfoButton(action: onExplainLate)
                        .accessibilityIdentifier("homePackLateInfo")
                }
            }
        case let .subtitle(text, emphasized):
            Text(text)
                .font(.pillie(15, weight: emphasized ? .semibold : .medium))
                .foregroundStyle(surface.palette?.subtitle ?? PillieTheme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Going late: the due tag fades out in 160 ms, the Late tag and line fade in from
    /// 160 to 360 ms (ENG-251). Reduce Motion keeps one plain cross-fade.
    private var lineTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .opacity.animation(.easeInOut(duration: 0.2).delay(0.16)),
            removal: .opacity.animation(PillieMotion.animation(for: .quick))
        )
    }
}

/// The amber "Late" tag beside the title (A2 · States and modules).
private struct HomeLateTag: View {
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 5) {
            PillieIcon(.clock, tone: .amberLine, size: 14)
            Text(PillieLocalization.string("home.countdown.late", locale: locale))
                .font(.pillie(13, weight: .bold))
                .foregroundStyle(PillieTheme.lateAmberText)
                .lineLimit(1)
        }
        .padding(.vertical, 3)
        .padding(.leading, 7)
        .padding(.trailing, 10)
        .background(Capsule().fill(Self.fill))
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("homePackLateTag")
    }

    private static let fill = Color(hex: "FFF3E6")
}

/// The ink i after the late line. It opens today's 24 hour sheet. 20 pt drawn, 44 pt to touch.
private struct HomePackInfoButton: View {
    let action: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            PillieIcon(.info, tone: .ink, size: 20)
                .dynamicTypeSize(.large)
                .padding(12)
                .contentShape(Rectangle())
                .padding(-12)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(PillieLocalization.string("home.window.info", locale: locale))
    }
}

/// The menu's clear glass circle with the set's `more` (ENG-254, "A2 · Liquid glass"), on the
/// pill card and the patch and ring card.
struct HomePackMenuLabel: View {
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

/// The dark "Take pill N" button under the pack, or once taken the note
/// "Next one tomorrow at 8:00 AM" with Undo. `label` is the button's words or that note.
struct HomeTakeFooter: View {
    let action: HomeTakeAction
    let label: String
    let onTake: (HomeTakeAction) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale

    var body: some View {
        Group {
            if action == .undo {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(label)
                        .font(.pillie(14, weight: .medium))
                        .foregroundStyle(PillieTheme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("homeNextNote")
                    Button { onTake(action) } label: {
                        Text(PillieLocalization.string("home.pack.undo", locale: locale))
                            .font(.pillie(14, weight: .bold))
                            .underline()
                            .foregroundStyle(PillieTheme.textPrimary)
                            .padding(.vertical, 13)
                            .padding(.horizontal, 8)
                            .contentShape(Rectangle())
                            .padding(.vertical, -13)
                            .padding(.horizontal, -8)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("homeUndoButton")
                }
                .padding(.horizontal, 4)
                .padding(.top, 2)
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
                    .background(PillieCappedCapsule(maxRadius: 28).fill(PillieTheme.dark))
                    .contentShape(PillieCappedCapsule(maxRadius: 28))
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

#Preview {
    HomePackCard(holdsTodayLog: false)
        .padding()
        .background(PillieTheme.bg)
        .environment(PillStore.previewStore())
}
