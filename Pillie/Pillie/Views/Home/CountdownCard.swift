//
//  CountdownCard.swift
//  Pillie
//

import SwiftUI

/// The A2 patch and ring card (ENG-249 board, built in ENG-267): the real patch or ring on a
/// white dish, the countdown beside it, the cycle strip, and on a task day the dark button.
/// The dish does what the button does.
struct CountdownCard<Menu: View>: View {
    let progress: HomeCountdownProgress
    let reminderTime: String
    var dueTag: HomeDueTag = .due
    /// How today's log reaches the card: the shake screen lands it with the ring and check still to come.
    var logArrival = PackCardLogArrival.pops
    /// The check-in's wash from the dish, used once the card is done (ENG-266).
    var wash: PackCardWash?
    /// Home's action for today. The button and the dish start it; `.undo` sits beside "On today".
    var take: HomeTakeAction?
    var onTake: (HomeTakeAction) -> Void = { _ in }
    /// Opens the dose window explainer while today's task is late; nil hides the i.
    var onExplainLate: (() -> Void)?
    /// The slot under the header: the white note or the quiet row (board 5, ENG-321).
    /// It outranks `lateLine`, which is about today, because a task from a past day that
    /// has no check-in is the older question.
    var notice: AnyView?
    /// Dashed cycle steps a tap asks that task's question about again.
    var askableCycleDays: Set<Int> = []
    var onAskCycleDay: (Int) -> Void = { _ in }
    /// Board 5G: while the new cycle's question is up the card offers no action of its own.
    var hidesAction = false
    /// The quiet line under the header after a late task (ENG-319). Home builds it.
    var lateLine: MissedDoseLine?
    @ViewBuilder let menu: Menu

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.packCardFooterCeiling) private var footerCeiling
    @Environment(\.packCardTodaySpot) private var dishSpot
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var cardWidth: CGFloat = 0
    @State private var shownTone: HomeCardTone?
    /// How far the button may ride: from its place up to the top of the dial.
    @State private var footerRideLimit: CGFloat = 0
    @State private var heroTop: CGFloat = 0

    private static var coordinateSpace: String { "countdownCard" }

    var body: some View {
        let tone = progress.tone
        let actionLabel = progress.actionLabel(locale: locale)
        let action: HomeTakeAction? = if let take, take != .undo, actionLabel != nil, !hidesAction { take } else { nil }
        VStack(alignment: .leading, spacing: 12) {
            CountdownHeader(
                title: progress.title(locale: locale),
                tag: progress.tag(reminderTime: reminderTime, locale: locale),
                dueTag: dueTag,
                reminderTime: reminderTime,
                onUndo: take == .undo ? { onTake(.undo) } : nil,
                onExplainLate: onExplainLate,
                menu: menu
            )

            // One slot, never two lines: board 5 draws the note or the row alone.
            if let notice {
                notice
            } else if let lateLine {
                lateLine
            }

            HStack(spacing: 16) {
                CountdownDial(
                    dial: progress.dial,
                    photo: progress.photo,
                    tone: tone,
                    holdsRing: logArrival == .lands,
                    spot: dishSpot,
                    label: actionLabel,
                    onTap: action.map { action in { onTake(action) } }
                )
                CountdownHero(
                    headline: progress.headline(locale: locale),
                    isOverdue: progress.dial == .overdue,
                    daysLeft: progress.daysLeft,
                    dayCount: progress.dayCount(locale: locale),
                    line: progress.countdownLine(locale: locale)
                )
            }
            .padding(2)
            .onGeometryChange(for: CGFloat.self) {
                $0.frame(in: .named(Self.coordinateSpace)).minY
            } action: { heroTop = $0 }

            CycleStrip(
                steps: progress.milestones.map { milestone in
                    CycleStrip.Step(milestone: milestone, label: progress.label(milestone.label, locale: locale))
                },
                tone: tone,
                askableCycleDays: askableCycleDays,
                onAsk: onAskCycleDay
            )

            if let action, let actionLabel {
                // Holds the button's place; the visible button is the overlay that rides.
                HomeTakeFooter(action: action, label: actionLabel, onTake: onTake)
                    .hidden()
                    .onGeometryChange(for: CGFloat.self) {
                        $0.frame(in: .named(Self.coordinateSpace)).minY
                    } action: { footerRideLimit = max(0, $0 - heroTop) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, action == nil ? 16 : 18)
        .coordinateSpace(.named(Self.coordinateSpace))
        .overlay {
            // When the card runs past the tab capsule the button rides 10 above it, like the pill card's (ENG-253).
            if let action, let actionLabel {
                ZStack(alignment: .bottom) {
                    Color.clear
                    PackCardFooterRide(fill: tone.surface.fill, ceiling: footerCeiling, rideLimit: footerRideLimit) {
                        HomeTakeFooter(action: action, label: actionLabel, onTake: onTake)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 18)
                }
                .clipShape(RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous))
            }
        }
        .background {
            // The dial sits at the leading edge: its middle is 98 in, 82 under the hero row's top.
            PackCardBackground(
                surface: surface(tone),
                center: CGPoint(x: layoutDirection == .rightToLeft ? cardWidth - 98 : 98, y: heroTop + 82),
                startRadius: 76
            )
        }
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { cardWidth = $0 }
        .animation(change(to: tone), value: progress)
        .onChange(of: tone, initial: true) { _, tone in shownTone = tone }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeCountdownCard")
    }

    /// Coral drifting to amber happens on its own; every other change is the standard one (ENG-251).
    /// A change while the app is away is simply there when it opens.
    private func surface(_ tone: HomeCardTone) -> PackCardSurface {
        var surface = tone.surface
        if tone == .done { surface.wash = wash }
        return surface
    }

    private func change(to tone: HomeCardTone) -> Animation? {
        // Under the shake screen the card changes unseen; its way back has its own motion.
        guard scenePhase == .active, logArrival == .pops, wash == nil else { return nil }
        return PillieMotion.animation(
            for: HomeCardTone.change(from: shownTone ?? tone, to: tone),
            accessibilityReduceMotion: reduceMotion
        )
    }
}

/// Colours the board draws on the card's own surface.
private extension HomeCardTone {
    /// Filled beads and the faint track under them.
    var bead: Color {
        switch self {
        case .rest: PillieTheme.breakLavenderText
        case .due, .late, .done: PillieTheme.IconTone.sage.line
        }
    }

    /// Strip labels that are not today's: a warmer grey on the coral and amber cards.
    var stripLabel: Color {
        switch self {
        case .due, .late: Color(hex: "6B6460")
        case .done, .rest: PillieTheme.textMuted
        }
    }
}

private struct CountdownHeader<Menu: View>: View {
    let title: String
    let tag: HomeCountdownProgress.Tag
    let dueTag: HomeDueTag
    let reminderTime: String
    let onUndo: (() -> Void)?
    let onExplainLate: (() -> Void)?
    let menu: Menu

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                Text(title)
                    .font(.pillie(22, weight: .bold))
                    .pillieTracking(-0.22)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("homeCountdownTitle")
                line
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)

            menu
        }
        .padding(.horizontal, 2)
        .padding(.top, 2)
    }

    @ViewBuilder
    private var line: some View {
        switch tag {
        case .next(let text):
            CountdownTag(glyph: .calendar, text: text, isAmber: false)
        case .due:
            CountdownTag(glyph: dueTag == .firstReminder ? .bell : .clock, text: dueText, isAmber: false)
                .onAppear {
                    if dueTag == .firstReminder { ProductAnalyticsTelemetry.live.firstReminderStateShown() }
                }
        case .late(let text):
            HStack(spacing: 8) {
                CountdownTag(glyph: .clock, text: text, isAmber: true)
                if let onExplainLate {
                    CountdownInfoButton(action: onExplainLate)
                }
            }
        case .overdue(let text):
            CountdownTag(glyph: .calendar, text: text, isAmber: true)
        case .logged(let text):
            HStack(spacing: 14) {
                Text(text)
                    .font(.pillie(16, weight: .semibold))
                    .foregroundStyle(PillieTheme.IconTone.sage.line)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("homeCountdownLogged")
                if let onUndo {
                    Button(action: onUndo) {
                        Text(PillieLocalization.string("home.pack.undo", locale: locale))
                            .font(.pillie(16, weight: .semibold))
                            .underline()
                            .foregroundStyle(PillieTheme.textPrimary)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 8)
                            .contentShape(Rectangle())
                            .padding(.vertical, -12)
                            .padding(.horizontal, -8)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("homeUndoButton")
                }
            }
            .frame(minHeight: 32)
        }
    }

    /// The time keeps its words together, so a long tag wraps after "Due".
    private var dueText: String {
        let time = reminderTime.replacingOccurrences(of: " ", with: "\u{00A0}")
        return switch dueTag {
        case .due: PillieLocalization.formatted("home.countdown.chip.due", locale: locale, arguments: time)
        case .dueToday: PillieLocalization.string("home.pack.tag.due_today", locale: locale)
        case .firstReminder: "\(PillieLocalization.string("today.first_reminder.card", locale: locale)) \(time)"
        // A new pack that was due belongs to the pill card (ENG-320); the words travel anyway.
        case .wasDue(let day): day
        }
    }
}

/// The tag under the title: white with an ink icon, or pale amber with the amber icon once late.
private struct CountdownTag: View {
    let glyph: PillieIcon.Glyph
    let text: String
    let isAmber: Bool

    var body: some View {
        HStack(spacing: 6) {
            PillieIcon(glyph, tone: isAmber ? .amber : .ink, size: 16)
            Text(text)
                .font(.pillie(16, weight: .bold))
                .foregroundStyle(isAmber ? PillieTheme.lateAmberText : PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 6)
        .padding(.leading, 9)
        .padding(.trailing, 13)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(isAmber ? Self.amberFill : .white))
        .padding(.leading, -2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("homeCountdownTag")
    }

    private static let amberFill = Color(hex: "FFF3E6")
}

/// The ink i after the late tag. It opens today's 24 hour sheet. 22 pt drawn, 44 pt to touch.
private struct CountdownInfoButton: View {
    let action: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            PillieIcon(.info, tone: .ink, size: 22)
                .dynamicTypeSize(.large)
                .padding(11)
                .contentShape(Rectangle())
                .padding(-11)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(PillieLocalization.string("home.window.info", locale: locale))
        .accessibilityIdentifier("homeCountdownLateInfo")
    }
}

// MARK: - Dial

/// The 160 pt dial. Quiet days: a 118 pt dish inside a faint track with one bead per day.
/// Task days: a 136 pt dish inside today's ring, with the tap badge or, once logged, the check.
private struct CountdownDial: View {
    let dial: HomeCountdownProgress.Dial
    let photo: HomeCountdownProgress.Photo
    let tone: HomeCardTone
    /// The shake screen is landing on the dish: the green ring and the check wait for it.
    var holdsRing = false
    /// Where the task day's dish is on screen, for the shake screen that grows out of it.
    var spot: ScreenSpot?
    /// What tapping the dish does, read by VoiceOver.
    let label: String?
    let onTap: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let size: CGFloat = 160

    var body: some View {
        if let onTap {
            Button(action: onTap) { face }
                .buttonStyle(DishButtonStyle())
                .accessibilityLabel(Text(label ?? ""))
                .accessibilityIdentifier("homeCountdownDial")
        } else {
            face
                .accessibilityHidden(true)
        }
    }

    private var face: some View {
        ZStack(alignment: .topLeading) {
            switch dial {
            case let .beads(count, passed):
                Circle()
                    .strokeBorder(tone.bead.opacity(0.2), lineWidth: 1.5)
                    .frame(width: 146, height: 146)
                    .padding(7)
                dish(118).padding(21)
                Beads(count: count, range: 0..<passed)
                    .fill(tone.bead)
                Beads(count: count, range: (passed + 1)..<count)
                    .fill(.white)
                Beads(count: count, range: passed..<(passed + 1), today: true)
                    .fill(.white)
                // Paper's 3 pt border sits inside the bead, so the stroke runs on a circle 3 pt smaller.
                Beads(count: count, range: passed..<(passed + 1), today: true, inset: 1.5)
                    .stroke(PillieTheme.textPrimary, lineWidth: 3)
            case .due, .late, .overdue, .logged:
                if !holdsRing {
                    ring.frame(width: 152, height: 152).padding(4)
                        .transition(ringTransition)
                }
                dish(136)
                    .modifier(ReportsSpot(spot: spot, photo: photo.assetName))
                    .padding(12)
                // The hand invites a tap, so it goes when the dish is not a button:
                // board 5G's card offers nothing of its own (ENG-321).
                if !holdsRing, onTap != nil || dial == .logged { badge }
            }
        }
        .frame(width: Self.size, height: Self.size, alignment: .topLeading)
        .contentShape(Circle())
    }

    private func dish(_ size: CGFloat) -> some View {
        Image(photo.assetName)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var ring: some View {
        switch dial {
        case .overdue:
            Circle().strokeBorder(
                PillieTheme.lateAmberText,
                style: StrokeStyle(lineWidth: 3, dash: [6, 3.3])
            )
        case .late:
            Circle().strokeBorder(PillieTheme.lateAmberText, lineWidth: 3.5)
        case .logged:
            Circle().strokeBorder(PillieTheme.IconTone.sage.line, lineWidth: 3.5)
        case .due, .beads:
            Circle().strokeBorder(PillieTheme.textPrimary, lineWidth: 3.5)
        }
    }

    @ViewBuilder
    private var badge: some View {
        if dial == .logged {
            // The check sits in a 42 pt circle of the card's colour, cut out of the ring.
            PillieIcon(.checkCircle, tone: .sage, size: 34)
                .dynamicTypeSize(.large)
                .frame(width: 42, height: 42)
                .background(Circle().fill(tone.surface.fill))
                .padding(.leading, 112)
                .padding(.top, -2)
                .transition(checkTransition)
        } else {
            PillieIcon(.tapHand, tone: .white, size: 19)
                .dynamicTypeSize(.large)
                .frame(width: 32, height: 32)
                .background(Circle().fill(PillieTheme.textPrimary))
                .padding(3)
                .background(Circle().fill(tone.surface.fill))
                .padding(.leading, 116)
                .padding(.top, 116)
        }
    }
}

private extension CountdownDial {
    /// The check pops in on the reward spring, from the ring it lands on. Reduce Motion fades it.
    var checkTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .scale(scale: 0.4).combined(with: .opacity)
            .animation(PillieMotion.animation(for: .rewardSpring).delay(holdsRingDelay))
    }

    /// After the shake screen lands, the check follows the ring by 60 ms.
    private var holdsRingDelay: Double { ShakeMotion.badgeAfterRing }

    /// The ring closes around the landed dish from 1.2 (ENG-251). Reduce Motion fades it.
    var ringTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .scale(scale: ShakeMotion.ringFrom).combined(with: .opacity).animation(ShakeMotion.ringIn),
            removal: .opacity
        )
    }
}

/// The dish presses in a touch, like the Take button.
private struct DishButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// Beads on a 73 pt circle around the dial's center, the first at the top and going clockwise
/// (counter-clockwise in right-to-left layouts, where shapes mirror). Seven beads are 12 pt and
/// today's 17; twenty-one are 8 pt and today's 14.
private struct Beads: Shape {
    let count: Int
    let range: Range<Int>
    var today = false
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let small = count > 7
        let diameter: CGFloat = (today ? (small ? 14 : 17) : (small ? 8 : 12)) - inset * 2
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        for index in range where index >= 0 && index < count {
            let angle = (-90 + Double(index) * 360 / Double(count)) * .pi / 180
            let point = CGPoint(x: center.x + 73 * cos(angle), y: center.y + 73 * sin(angle))
            path.addEllipse(in: CGRect(
                x: point.x - diameter / 2, y: point.y - diameter / 2, width: diameter, height: diameter
            ))
        }
        return path
    }
}

private extension HomeCountdownProgress.Photo {
    var assetName: String {
        switch self {
        case .patch: "DishPatch"
        case .patchPouch: "DishPatchPouch"
        case .ring: "DishRing"
        case .ringPouch: "DishRingPouch"
        }
    }
}

// MARK: - Countdown

private struct CountdownHero: View {
    let headline: String?
    let isOverdue: Bool
    let daysLeft: Int
    let dayCount: String
    let line: String

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let headline {
                // "Overdue" is longer than "Today" and "Late", so the board sets it at 34.
                Text(headline)
                    .font(.pillie(isOverdue ? 34 : 40, weight: .extraBold))
                    .pillieTracking(isOverdue ? -0.68 : -0.8)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(height: isOverdue ? 40 : 44)
                    .accessibilityIdentifier("homeCountdownHeadline")
            } else {
                count
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: dayCount))
                    .accessibilityIdentifier("homeCountdownDays")
                // Paper sets "until you take it off" on one line in a 138 pt column; iOS draws Allo a
                // hair wider, so a line that misses by a point or two tightens before it wraps.
                ViewThatFits(in: .horizontal) {
                    lineText.lineLimit(1)
                    lineText.pillieTracking(-0.2).lineLimit(1)
                    lineText.fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("homeCountdownLine")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// "4 days" with the number at 60 and the unit at 22, 7 apart, wherever the locale puts the number.
    @ViewBuilder
    private var count: some View {
        if let parts = numberParts {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                if !parts.before.isEmpty { unit(parts.before) }
                Text(verbatim: parts.number)
                    .font(.pillie(60, weight: .extraBold))
                    .pillieTracking(-1.8)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .contentTransition(.numericText(value: Double(daysLeft)))
                    .frame(height: 58)
                if !parts.after.isEmpty { unit(parts.after) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
        } else {
            unit(dayCount)
        }
    }

    private var lineText: some View {
        Text(line)
            .font(.pillie(16, weight: .medium))
            .foregroundStyle(PillieTheme.textPrimary)
    }

    private func unit(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.pillie(22, weight: .bold))
            .foregroundStyle(PillieTheme.textPrimary)
    }

    private var numberParts: (before: String, number: String, after: String)? {
        let candidates = [String(daysLeft), daysLeft.formatted(.number.locale(locale))]
        for number in candidates {
            if let range = dayCount.range(of: number) {
                return (
                    String(dayCount[..<range.lowerBound]).trimmingCharacters(in: .whitespaces),
                    number,
                    String(dayCount[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                )
            }
        }
        return nil
    }
}

// MARK: - Cycle strip

/// The cycle along the bottom of the card: Patch 1, 2, 3, Off, New pack, or In, Out, Back in.
/// Steps sit 56 pt wide; the space between two steps follows the weeks between them.
private struct CycleStrip: View {
    struct Step: Identifiable {
        let milestone: HomeCountdownProgress.Milestone
        let label: String
        var id: Int { milestone.id }
    }

    let steps: [Step]
    let tone: HomeCardTone
    var askableCycleDays: Set<Int> = []
    var onAsk: (Int) -> Void = { _ in }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                if index > 0 {
                    // One flexible gap per week, so the ring's three weeks in take three times the week out.
                    let weeks = max(1, (step.milestone.cycleDay - steps[index - 1].milestone.cycleDay) / 7)
                    ForEach(0..<weeks, id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
                    }
                }
                CycleStep(
                    step: step,
                    labelColor: tone.stripLabel,
                    onAsk: askableCycleDays.contains(step.milestone.cycleDay)
                        ? { onAsk(step.milestone.cycleDay) }
                        : nil
                )
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 9)
        .padding(.horizontal, 10)
        .background(alignment: .top) {
            Capsule()
                .fill(PillieTheme.textPrimary.opacity(0x24 / 255))
                .frame(height: 2)
                .padding(.horizontal, 38)
                .padding(.top, 18)
        }
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0x8C / 255)))
    }
}

private struct CycleStep: View {
    let step: CycleStrip.Step
    let labelColor: Color
    /// Asks this task's question again; nil on a step a tap does nothing to (ENG-321).
    var onAsk: (() -> Void)?

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 4) {
            CycleMark(mark: step.milestone.mark)
            Text(verbatim: step.label)
                .font(.pillie(11, weight: step.milestone.isFocus ? .bold : .semibold))
                .foregroundStyle(step.milestone.isFocus ? PillieTheme.textPrimary : labelColor)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 14)
        }
        .frame(width: 56)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .contentShape(Rectangle())
        .onTapGesture { onAsk?() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: step.label))
        .accessibilityValue(Text(verbatim: step.milestone.mark.value(locale: locale)))
        .accessibilityHint(Text(verbatim: onAsk == nil
            ? ""
            : PillieLocalization.string("missed_dose.cycle.step.answer", locale: locale)))
        .accessibilityAddTraits(onAsk == nil ? [] : .isButton)
        .accessibilityIdentifier("countdownMilestone.\(step.milestone.cycleDay)")
    }
}

private extension HomeCountdownProgress.Mark {
    /// VoiceOver reads a dashed step as "missed" (ENG-321); the rest keep their raw name.
    func value(locale: Locale) -> String {
        switch self {
        case .overdue: PillieLocalization.string("missed_dose.cycle.step.missed", locale: locale)
        case .done, .current, .late, .rest, .upcoming: "\(self)"
        }
    }
}

/// An 18 pt step mark. Done and the week off are icons from the set; the rings are the
/// board's 24 grid circles (r 8.5) scaled to 18.
private struct CycleMark: View {
    let mark: HomeCountdownProgress.Mark

    private static let scale: CGFloat = 18 / 24

    var body: some View {
        Group {
            switch mark {
            case .done:
                PillieIcon(.checkCircle, tone: .sage, size: 18)
            case .rest:
                PillieIcon(.pauseCircle, tone: .lavender, size: 18)
            case .current:
                ring(PillieTheme.textPrimary, width: 3.2)
            case .late:
                ring(PillieTheme.lateAmberText, width: 3.2)
            case .overdue:
                ring(PillieTheme.lateAmberText, width: 2.6, dash: [3.4, 3.3])
            case .upcoming:
                ring(PillieTheme.textPrimary.opacity(0.28), width: 2)
            }
        }
        .dynamicTypeSize(.large)
        .frame(width: 18, height: 18)
    }

    private func ring(_ color: Color, width: CGFloat, dash: [CGFloat] = []) -> some View {
        Circle()
            .fill(.white)
            .overlay(Circle().stroke(color, style: StrokeStyle(lineWidth: width * Self.scale, dash: dash.map { $0 * Self.scale })))
            .frame(width: 17 * Self.scale, height: 17 * Self.scale)
    }
}
