//
//  HistoryMonthPage.swift
//  Pillie
//

import SwiftUI

enum HistoryMonthMetrics {
    static let rowHeight: CGFloat = 44
    static let rowSpacing: CGFloat = 10
    static let circleSize: CGFloat = 44
    static let runInset: CGFloat = 3

    static func weeksHeight(weekCount: Int) -> CGFloat {
        guard weekCount > 0 else { return 0 }
        return CGFloat(weekCount) * rowHeight + CGFloat(weekCount - 1) * rowSpacing
    }

    static var tallestWeeksHeight: CGFloat {
        weeksHeight(weekCount: CalendarMonthLayout.reservedWeekCount)
    }
}

/// One month's week rows. It is a pure function of its model, so the pager can
/// rebind a page without touching the store.
struct HistoryMonthPage: View, Equatable {
    let model: HistoryMonthModel
    var onDayTap: ((Int) -> Void)?

    static func == (lhs: HistoryMonthPage, rhs: HistoryMonthPage) -> Bool {
        lhs.model == rhs.model && (lhs.onDayTap == nil) == (rhs.onDayTap == nil)
    }

    var body: some View {
        VStack(spacing: HistoryMonthMetrics.rowSpacing) {
            ForEach(model.weeks) { row in
                HistoryWeekRowView(row: row, monthID: model.id, onDayTap: onDayTap)
                    .equatable()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// A week row is its own view so a fold (ENG-269) can slide and clip rows one by one.
struct HistoryWeekRowView: View, Equatable {
    let row: HistoryWeekRow
    let monthID: String
    var onDayTap: ((Int) -> Void)?

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.locale) private var locale

    static func == (lhs: HistoryWeekRowView, rhs: HistoryWeekRowView) -> Bool {
        lhs.row == rhs.row && lhs.monthID == rhs.monthID
            && (lhs.onDayTap == nil) == (rhs.onDayTap == nil)
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<CalendarMonthLayout.daysInWeek, id: \.self) { column in
                Group {
                    if let cell = row.cells.first(where: { $0.column == column }) {
                        dayView(cell)
                    } else {
                        Color.clear
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(height: HistoryMonthMetrics.rowHeight)
        .background {
            ZStack {
                ForEach(row.runs) { run in
                    runView(run)
                }
            }
        }
    }

    @ViewBuilder
    private func runView(_ run: HistoryRun) -> some View {
        let shape = HistoryRunShape(run: run, mirrored: layoutDirection == .rightToLeft)
        switch run.tone {
        case .done:
            shape.fill(PillieTheme.doneGreen)
        case .doneBefore:
            shape.fill(PillieTheme.sage)
        case .breakPast:
            shape.fill(PillieTheme.breakLavender)
        case .breakAhead:
            HistoryRunShape(run: run, mirrored: layoutDirection == .rightToLeft, outlineInset: 0.75)
                .stroke(PillieTheme.breakLavenderLine, style: Self.dash)
        case .faint, .plain, .missed:
            EmptyView()
        }
    }

    private static let dash = StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [4, 3.5])

    @ViewBuilder
    private func dayView(_ cell: HistoryDayCell) -> some View {
        let content = HistoryDayMark(cell: cell)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(cell.accessibilityLabel)

        if cell.isEditable, let onDayTap {
            Button {
                onDayTap(cell.day)
            } label: {
                content
            }
            .buttonStyle(.plain)
            .accessibilityHint(PillieLocalization.string("history.dayCorrection.accessibilityHint", locale: locale))
            .accessibilityIdentifier("historyEditableDay.\(monthID).\(cell.day)")
        } else {
            content
        }
    }
}

private struct HistoryDayMark: View {
    let cell: HistoryDayCell

    var body: some View {
        ZStack {
            if cell.isToday {
                Circle()
                    .fill(cell.tone == .done ? PillieTheme.doneGreen : .clear)
                    .strokeBorder(PillieTheme.textPrimary, lineWidth: 2.5)
                    .frame(width: HistoryMonthMetrics.circleSize, height: HistoryMonthMetrics.circleSize)
            } else if cell.tone == .missed {
                Circle()
                    .strokeBorder(PillieTheme.amberText, style: StrokeStyle(lineWidth: 1.5, dash: [3.5, 3]))
                    .frame(width: HistoryMonthMetrics.circleSize, height: HistoryMonthMetrics.circleSize)
            }

            Text(verbatim: "\(cell.day)")
                .font(.pillie(16, weight: weight))
                .foregroundStyle(color)
                .monospacedDigit()

            if let marker = cell.marker {
                Circle()
                    .fill(marker == .patchChange ? PillieTheme.patchChangeRose : PillieTheme.ringReinsertCoral)
                    .frame(width: 4, height: 4)
                    .offset(y: 13)
            }
        }
    }

    private var weight: PillieFontWeight {
        if cell.isToday { return .bold }
        switch cell.tone {
        case .done, .missed: return .semibold
        case .faint, .plain, .doneBefore, .breakPast, .breakAhead: return .medium
        }
    }

    private var color: Color {
        if cell.isToday { return PillieTheme.textPrimary }
        switch cell.tone {
        case .faint, .breakAhead: return PillieTheme.textFaint
        case .plain, .doneBefore: return PillieTheme.textSoft
        case .done: return PillieTheme.textPrimary
        case .missed: return PillieTheme.amberText
        case .breakPast: return PillieTheme.breakLavenderText
        }
    }
}

/// A fused run across whole columns. Rounded ends unless the run carries on past
/// the row's edge; an outline leaves those cut ends open.
struct HistoryRunShape: Shape {
    let run: HistoryRun
    var mirrored = false
    var outlineInset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let columnWidth = rect.width / CGFloat(CalendarMonthLayout.daysInWeek)
        let minX = CGFloat(run.startColumn) * columnWidth
            + (run.insetBefore ? HistoryMonthMetrics.runInset : 0)
            + (run.opensBefore ? 0 : outlineInset)
        let maxX = CGFloat(run.endColumn + 1) * columnWidth
            - (run.insetAfter ? HistoryMonthMetrics.runInset : 0)
            - (run.opensAfter ? 0 : outlineInset)
        let minY = rect.minY + outlineInset
        let maxY = rect.maxY - outlineInset
        let radius = (maxY - minY) / 2
        let isOutline = outlineInset > 0

        var path = Path()
        // A lone day on a narrow phone can be thinner than the row is tall.
        if maxX - minX < radius * 2 {
            path.addEllipse(in: CGRect(x: minX, y: minY, width: max(maxX - minX, 0), height: maxY - minY))
            return mirrored ? path.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: rect.width, ty: 0)) : path
        }
        if run.opensBefore {
            path.move(to: CGPoint(x: minX, y: maxY))
            if isOutline { path.move(to: CGPoint(x: minX, y: minY)) } else { path.addLine(to: CGPoint(x: minX, y: minY)) }
        } else {
            path.move(to: CGPoint(x: minX + radius, y: maxY))
            path.addArc(
                center: CGPoint(x: minX + radius, y: minY + radius),
                radius: radius,
                startAngle: .degrees(90),
                endAngle: .degrees(270),
                clockwise: false
            )
        }
        if run.opensAfter {
            path.addLine(to: CGPoint(x: maxX, y: minY))
            if isOutline { path.move(to: CGPoint(x: maxX, y: maxY)) } else { path.addLine(to: CGPoint(x: maxX, y: maxY)) }
        } else {
            path.addLine(to: CGPoint(x: maxX - radius, y: minY))
            path.addArc(
                center: CGPoint(x: maxX - radius, y: minY + radius),
                radius: radius,
                startAngle: .degrees(270),
                endAngle: .degrees(90),
                clockwise: false
            )
        }
        path.addLine(to: CGPoint(x: run.opensBefore ? minX : minX + radius, y: maxY))
        if !isOutline { path.closeSubpath() }

        guard mirrored else { return path }
        return path.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: rect.width, ty: 0))
    }
}
