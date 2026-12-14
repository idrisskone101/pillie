//
//  HistoryDayList.swift
//  Pillie
//

import SwiftUI

/// The days under the folded week, newest first (ENG-269). Tapping a row shows
/// that day in the day card, as tapping it in the month does.
struct HistoryDayList: View, Equatable {
    let rows: [HistoryDayListRow]
    let selection: HistoryDaySelection
    var onSelect: (HistoryDayListRow) -> Void = { _ in }

    static func == (lhs: HistoryDayList, rhs: HistoryDayList) -> Bool {
        lhs.rows == rhs.rows && lhs.selection === rhs.selection
    }

    var body: some View {
        let selected = selection.date
        VStack(spacing: 0) {
            ForEach(rows) { row in
                Button {
                    onSelect(row)
                } label: {
                    HistoryDayListRowLabel(row: row, showsLine: row.id != rows.last?.id)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.label)
                .accessibilityValue(row.status.text)
                .accessibilityAddTraits(row.date == selected ? .isSelected : [])
                .accessibilityIdentifier("historyListDay.\(row.monthID).\(row.day)")
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 8)
        .padding(.horizontal, 12)
    }
}

private struct HistoryDayListRowLabel: View {
    let row: HistoryDayListRow
    let showsLine: Bool

    var body: some View {
        HStack(spacing: 12) {
            dot
                .frame(width: 10, height: 10)
            Text(row.label)
                .font(.pillie(16, weight: .semibold))
                .foregroundStyle(isMissed ? PillieTheme.lateAmberText : PillieTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(row.status.text)
                .font(.pillie(15))
                .foregroundStyle(isMissed ? PillieTheme.lateAmberText : PillieTheme.textMuted)
        }
        .lineLimit(1)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) {
            if showsLine {
                PillieTheme.listLine.frame(height: 1)
            }
        }
    }

    private var isMissed: Bool { row.status.tone == .missed }

    @ViewBuilder
    private var dot: some View {
        switch row.status.tone {
        case .done:
            Circle().fill(PillieTheme.verifiedGreen)
        case .doneBefore:
            Circle().fill(PillieTheme.doneGreen)
        case .missed:
            Circle().strokeBorder(PillieTheme.amberText, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2]))
        case .breakDay:
            Circle().fill(PillieTheme.breakLavenderLine)
        }
    }
}
