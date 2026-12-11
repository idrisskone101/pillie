//
//  HistoryDaySlot.swift
//  Pillie
//

import SwiftUI

/// What sits in the white month card under the month.
enum HistoryDaySlotContent: Equatable {
    case today(Day)
    /// A day tapped in the month (ENG-268). Tapping it again, or today, goes back to today.
    case selected(Day)
    case beforeStart(month: String, started: String)
    case ahead(month: String, title: String, body: String?)

    struct Day: Equatable {
        enum Mark: Equatable {
            case pillTile(String)
            /// A patch or ring photo from Home's dish.
            case dish(String)
        }

        enum Ring: Equatable {
            case today
            case done
            case missed
            case breakDay
            case plain
        }

        enum Detail: Equatable {
            case streak(String)
            case late(String)
            /// A watering can covered this missed day: the day is still missed everywhere else.
            case canCovered(String)
        }

        /// The row that opens the missed dose page (board 3D). Nil with the switch off and on
        /// every day the calendar does not read as missed.
        struct WhereToCheck: Equatable {
            let label: MissedDosePageLabel
            /// "SOGC · Stay on Schedule", or nil where no source has a page.
            let source: String?
        }

        let date: String
        let title: String?
        let detail: Detail?
        let mark: Mark
        let ring: Ring
        /// The day's correction choices. Nil for today and for a day that cannot be corrected.
        let correction: HistoryEditableDay?
        let whereToCheck: WhereToCheck?
    }
}

struct HistoryDaySlot: View, Equatable {
    let content: HistoryDaySlotContent
    var onCorrect: (DayCorrectionOutcome, HistoryEditableDay) -> Void = { _, _ in }

    @Environment(\.locale) private var locale
    @Environment(\.openMissedDosePage) private var openMissedDosePage
    /// The "Where to check" row, which the missed dose page grows from.
    @State private var whereToCheckSpot = ScreenSpot()

    static func == (lhs: HistoryDaySlot, rhs: HistoryDaySlot) -> Bool {
        lhs.content == rhs.content
    }

    var body: some View {
        Group {
            switch content {
            case .today(let day):
                dayCard(day, padding: 18)
            case .selected(let day):
                dayCard(day, padding: 16)
            case .beforeStart(let month, let started):
                edgeCard(month: month, title: PillieLocalization.string("history.month.before_start.title", locale: locale), body: started, bodyColor: PillieTheme.textMuted)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("historyDaySlot")
            case .ahead(let month, let title, let body):
                edgeCard(month: month, title: title, body: body, bodyColor: PillieTheme.breakLavenderText)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("historyDaySlot")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PillieTheme.daySurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func dayCard(_ day: HistoryDaySlotContent.Day, padding: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                HistoryDayMarkView(mark: day.mark, ring: day.ring)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(day.date)
                        .font(.pillie(13, weight: .semibold))
                        .foregroundStyle(PillieTheme.textMuted)
                    if let title = day.title {
                        Text(title)
                            .font(.pillie(18, weight: .bold))
                            .foregroundStyle(PillieTheme.textPrimary)
                    }
                    switch day.detail {
                    case .streak(let text), .canCovered(let text):
                        Text(text)
                            .font(.pillie(14, weight: .medium))
                            .foregroundStyle(PillieTheme.IconTone.sage.line)
                    case .late(let text):
                        Text(text)
                            .font(.pillie(14, weight: .medium))
                            .foregroundStyle(PillieTheme.amberText)
                    case nil:
                        EmptyView()
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("historyDaySlot")

            if let whereToCheck = day.whereToCheck {
                whereToCheckRow(whereToCheck)
            }

            if let correction = day.correction {
                HistoryDayCorrectionButtons(day: correction, onCorrect: onCorrect)
            }
        }
        .padding(padding)
    }

    /// Board 3D: between the day and its three answers, the way to the missed dose page.
    private func whereToCheckRow(_ whereToCheck: HistoryDaySlotContent.Day.WhereToCheck) -> some View {
        Button {
            openMissedDosePage(whereToCheck.label, from: MissedDosePageOrigin(
                spot: whereToCheckSpot, cornerRadius: 18, fill: PillieTheme.coralLight
            ))
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(PillieLocalization.string("missed_dose.line.where_to_check", locale: locale))
                        .font(.pillie(15, weight: .semibold))
                        .foregroundStyle(PillieTheme.textPrimary)
                    if let source = whereToCheck.source {
                        Text(verbatim: source)
                            .font(.pillie(13))
                            .foregroundStyle(PillieTheme.textMuted)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                PillieIcon(.chevronRight, tone: .ink, size: 16)
            }
            .padding(.vertical, 12)
            .padding(.leading, 16)
            .padding(.trailing, 14)
            .background(PillieTheme.coralLight, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .modifier(ReportsSpot(spot: whereToCheckSpot))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("historyWhereToCheck")
    }

    private func edgeCard(month: String, title: String, body: String?, bodyColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(month)
                .font(.pillie(13, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
            Text(title)
                .font(.pillie(18, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
            if let body {
                Text(body)
                    .font(.pillie(14, weight: .medium))
                    .foregroundStyle(bodyColor)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
    }
}

/// The blister, or the patch or ring dish, in its ring, 64 pt.
private struct HistoryDayMarkView: View {
    let mark: HistoryDaySlotContent.Day.Mark
    let ring: HistoryDaySlotContent.Day.Ring

    var body: some View {
        ZStack {
            switch mark {
            case .pillTile(let asset):
                // The photo's white square is cut away to the blister, as on the pack card.
                Image(asset)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 56 / 0.545, height: 56 / 0.545)
                    .frame(width: 56, height: 56)
                    .clipShape(Circle())
            case .dish(let asset):
                Image(asset)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(Circle())
            }
            ringView
        }
        .frame(width: 64, height: 64)
    }

    @ViewBuilder
    private var ringView: some View {
        switch ring {
        case .today:
            Circle().strokeBorder(PillieTheme.textPrimary, lineWidth: 2.5)
        case .done:
            Circle().strokeBorder(PillieTheme.verifiedGreen, lineWidth: 2.5)
        case .missed:
            Circle().strokeBorder(PillieTheme.amberText, style: StrokeStyle(lineWidth: 1.5, dash: [3.5, 3]))
        case .breakDay:
            Circle().strokeBorder(PillieTheme.breakLavenderLine, lineWidth: 1.5)
        case .plain:
            Circle().strokeBorder(PillieTheme.hairlineStrong, lineWidth: 1.5)
        }
    }
}

/// Taken, missed and break for a selected past day. Each choice runs the same
/// correction the day sheet runs; the day's current state wears the ink ring.
private struct HistoryDayCorrectionButtons: View {
    let day: HistoryEditableDay
    let onCorrect: (DayCorrectionOutcome, HistoryEditableDay) -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 10) {
            ForEach(day.options.selectableOutcomes, id: \.self) { outcome in
                button(outcome)
            }
        }
    }

    private func button(_ outcome: DayCorrectionOutcome) -> some View {
        let isCurrent = day.options.currentOutcome == outcome
        return Button {
            guard day.options.allows(outcome) else { return }
            onCorrect(outcome, day)
        } label: {
            PillieIcon(glyph(outcome), tone: tone(outcome), size: 24)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background {
                    Capsule()
                        .fill(isCurrent ? PillieTheme.cardWhite : PillieTheme.dayButton)
                        .strokeBorder(isCurrent ? PillieTheme.textPrimary : .clear, lineWidth: 2)
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(PillieLocalization.string("history.dayCorrection.\(outcome.localizationKey).title", locale: locale))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityIdentifier("historyDayAction.\(outcome.rawValue)")
    }

    private func glyph(_ outcome: DayCorrectionOutcome) -> PillieIcon.Glyph {
        switch outcome {
        case .taken: .checkCircle
        case .unlogged: .xCircle
        case .breakDay: .pauseCircle
        }
    }

    private func tone(_ outcome: DayCorrectionOutcome) -> PillieIcon.Tone {
        switch outcome {
        case .taken: .sage
        case .unlogged: .amber
        case .breakDay: .lavender
        }
    }
}

/// The small mark under the last week. Tapping it folds the month to the week
/// and opens it again (ENG-269); pulling the card does the same.
struct HistoryMonthGrabber: View {
    let isFolded: Bool
    let action: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            Capsule()
                .fill(PillieTheme.hairline)
                .frame(width: 36, height: 5)
                .padding(.top, 2)
                .padding(.bottom, 4)
                .frame(maxWidth: .infinity)
                // The gaps above and below take the tap too.
                .padding(.vertical, HistoryMonthMetrics.rowSpacing)
                .contentShape(Rectangle())
                .padding(.vertical, -HistoryMonthMetrics.rowSpacing)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(PillieLocalization.string(isFolded ? "history.fold.show_month" : "history.fold.show_week", locale: locale))
        .accessibilityIdentifier("historyFoldGrabber")
    }
}

/// Returns History to today: today's month while the month is open, this week
/// while it is folded (feedback F4). The host shows it only away from today.
struct HistoryTodayButton: View {
    let action: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            Text(PillieLocalization.string("home.countdown.today", locale: locale))
                .font(.pillie(14, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(PillieTheme.bg, in: Capsule())
                .overlay(Capsule().strokeBorder(PillieTheme.hairline, lineWidth: 1))
                // A 44 pt touch target that adds nothing to the header's height.
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                .padding(.vertical, -12)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("historyToday")
    }
}

/// The next patch change or ring day, counted from today.
struct HistoryChangeCountdown: Equatable {
    let days: Int
    let marker: HistoryDayCell.Marker
    /// The ring comes out that day; any other ring day puts one in.
    var isRingRemoval = false

    /// What VoiceOver calls the day the chip counts to.
    var labelKey: String {
        switch marker {
        case .patchChange: "history.legend.patch_change"
        case .ringChange: isRingRemoval ? "home.countdown.task.ring_out" : "history.legend.ring_reinsert"
        }
    }
}

/// Done, missed, the next break and the next change day. Each hides when empty (ENG-256).
struct HistoryStatChips: View, Equatable {
    let done: Int
    let missed: Int
    let breakIn: Int?
    var changeIn: HistoryChangeCountdown?

    @Environment(\.locale) private var locale

    static func == (lhs: HistoryStatChips, rhs: HistoryStatChips) -> Bool {
        lhs.done == rhs.done && lhs.missed == rhs.missed && lhs.breakIn == rhs.breakIn && lhs.changeIn == rhs.changeIn
    }

    var body: some View {
        HStack(spacing: 8) {
            if done > 0 {
                chip(.checkCircle, tone: .sage, text: done.formatted(.number.locale(locale)), background: PillieTheme.sage, textColor: PillieTheme.textPrimary)
                    .accessibilityLabel(PillieLocalization.string("history.legend.completed", locale: locale))
                    .accessibilityValue(done.formatted(.number.locale(locale)))
                    .accessibilityIdentifier("historyChip.done")
            }
            if missed > 0 {
                chip(.xCircle, tone: .amber, text: missed.formatted(.number.locale(locale)), background: PillieTheme.amber.opacity(0.24), textColor: PillieTheme.lateAmberText)
                    .accessibilityLabel(PillieLocalization.string("history.legend.unlogged", locale: locale))
                    .accessibilityValue(missed.formatted(.number.locale(locale)))
                    .accessibilityIdentifier("historyChip.missed")
            }
            if let breakIn {
                let text = PillieLocalization.formatted("history.chip.break_in", locale: locale, arguments: Int64(breakIn))
                chip(.pauseCircle, tone: .lavender, text: text, background: PillieTheme.breakLavender, textColor: PillieTheme.breakLavenderText)
                    .accessibilityLabel(PillieLocalization.string("history.legend.break", locale: locale))
                    .accessibilityValue(text)
                    .accessibilityIdentifier("historyChip.break")
            }
            if let changeIn {
                let text = PillieLocalization.formatted("history.chip.break_in", locale: locale, arguments: Int64(changeIn.days))
                let isRing = changeIn.marker == .ringChange
                chip(
                    .cycleCircle,
                    tone: isRing ? .ringCoral : .rose,
                    text: text,
                    background: isRing ? PillieTheme.changeCoralTint : PillieTheme.changeRoseTint,
                    textColor: (isRing ? PillieTheme.IconTone.ringCoral : PillieTheme.IconTone.rose).line
                )
                    .accessibilityLabel(PillieLocalization.string(changeIn.labelKey, locale: locale))
                    .accessibilityValue(text)
                    .accessibilityIdentifier("historyChip.change")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chip(
        _ glyph: PillieIcon.Glyph,
        tone: PillieIcon.Tone,
        text: String,
        background: Color,
        textColor: Color
    ) -> some View {
        HStack(spacing: 8) {
            PillieIcon(glyph, tone: tone, size: 22)
            Text(text)
                .font(.pillie(16, weight: .bold))
                .foregroundStyle(textColor)
                .monospacedDigit()
        }
        .padding(.vertical, 6)
        .padding(.leading, 7)
        .padding(.trailing, 14)
        .background(background, in: Capsule())
        .accessibilityElement(children: .ignore)
    }
}

/// The streak beside the title. Hidden at zero (ENG-256).
struct HistoryStreakChip: View {
    let streak: Int
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 6) {
            PillieIcon(.flame, tone: .coral, size: 20)
            Text(streak.formatted(.number.locale(locale)))
                .font(.pillie(20, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .monospacedDigit()
        }
        .padding(.vertical, 8)
        .padding(.leading, 12)
        .padding(.trailing, 16)
        .background {
            Capsule()
                .fill(PillieTheme.cardWhite)
                .overlay(Capsule().strokeBorder(PillieTheme.listLine, lineWidth: 1))
                .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PillieLocalization.formatted("history.day.streak", locale: locale, arguments: Int64(streak)))
        .accessibilityIdentifier("historyStreakChip")
    }
}
