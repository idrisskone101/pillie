//
//  HistoryDaySlot.swift
//  Pillie
//

import SwiftUI

/// What sits in the white month card under the month. ENG-268 adds the day card
/// for a selected day as another case.
enum HistoryDaySlotContent: Equatable {
    case today(Today)
    case beforeStart(month: String, started: String)
    case ahead(month: String, title: String, body: String?)

    struct Today: Equatable {
        enum Mark: Equatable {
            case pillTile(String)
            case icon(PillieIcon.Glyph)
        }

        let date: String
        let title: String?
        let streak: String?
        let mark: Mark
    }
}

struct HistoryDaySlot: View, Equatable {
    let content: HistoryDaySlotContent

    @Environment(\.locale) private var locale

    static func == (lhs: HistoryDaySlot, rhs: HistoryDaySlot) -> Bool {
        lhs.content == rhs.content
    }

    var body: some View {
        Group {
            switch content {
            case .today(let today):
                todayCard(today)
            case .beforeStart(let month, let started):
                edgeCard(month: month, title: PillieLocalization.string("history.month.before_start.title", locale: locale), body: started, bodyColor: PillieTheme.textMuted)
            case .ahead(let month, let title, let body):
                edgeCard(month: month, title: title, body: body, bodyColor: PillieTheme.breakLavenderText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PillieTheme.daySurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("historyDaySlot")
    }

    private func todayCard(_ today: HistoryDaySlotContent.Today) -> some View {
        HStack(spacing: 16) {
            ZStack {
                switch today.mark {
                case .pillTile(let asset):
                    Image(asset)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 56, height: 56)
                case .icon(let glyph):
                    PillieIcon(glyph, tone: .coral, size: 28)
                }
                Circle()
                    .strokeBorder(PillieTheme.textPrimary, lineWidth: 2.5)
            }
            .frame(width: 64, height: 64)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(today.date)
                    .font(.pillie(13, weight: .semibold))
                    .foregroundStyle(PillieTheme.textMuted)
                if let title = today.title {
                    Text(title)
                        .font(.pillie(18, weight: .bold))
                        .foregroundStyle(PillieTheme.textPrimary)
                }
                if let streak = today.streak {
                    Text(streak)
                        .font(.pillie(14, weight: .medium))
                        .foregroundStyle(PillieTheme.IconTone.sage.line)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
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

/// The small mark under the last week. Inert until ENG-269 gives it the fold.
struct HistoryMonthGrabber: View {
    var body: some View {
        Capsule()
            .fill(PillieTheme.hairline)
            .frame(width: 36, height: 5)
            .padding(.top, 2)
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

/// Done, missed and the next break. Each hides at zero (ENG-256).
struct HistoryStatChips: View, Equatable {
    let done: Int
    let missed: Int
    let breakIn: Int?

    @Environment(\.locale) private var locale

    static func == (lhs: HistoryStatChips, rhs: HistoryStatChips) -> Bool {
        lhs.done == rhs.done && lhs.missed == rhs.missed && lhs.breakIn == rhs.breakIn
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
                .overlay(Capsule().strokeBorder(Color(hex: "F0EEEA"), lineWidth: 1))
                .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PillieLocalization.formatted("history.day.streak", locale: locale, arguments: Int64(streak)))
        .accessibilityIdentifier("historyStreakChip")
    }
}
