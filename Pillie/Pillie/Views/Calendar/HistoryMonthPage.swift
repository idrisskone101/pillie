//
//  HistoryMonthPage.swift
//  Pillie
//

import SwiftUI

enum HistoryMonthMetrics {
    static let rowHeight = HistoryFoldGeometry.rowHeight
    static let rowSpacing = HistoryFoldGeometry.rowSpacing
    static let circleSize: CGFloat = 44
    static let runInset: CGFloat = 3
    /// The selected day's ring (a 2 pt cream gap and a 2 pt ink line) reaches this far past its row.
    static let selectionOutset: CGFloat = 4
    /// The week rows are clipped this far above the first row, at the bottom edge of
    /// the weekday letters, so a folding month slides out under them (ENG-269).
    static let clipOutsetTop = rowSpacing

    static func weeksHeight(weekCount: Int) -> CGFloat {
        guard weekCount > 0 else { return 0 }
        return CGFloat(weekCount) * rowHeight + CGFloat(weekCount - 1) * rowSpacing
    }

    static var tallestWeeksHeight: CGFloat {
        weeksHeight(weekCount: CalendarMonthLayout.reservedWeekCount)
    }
}

/// Which day the History month has selected (ENG-268). Pages read it in their
/// body, so a tap redraws the one or two week rows whose cells changed and never
/// rebuilds a month's models.
@MainActor
@Observable
final class HistoryDaySelection {
    private(set) var date: Date?
    private(set) var monthID: String?
    private(set) var day: Int?

    func select(_ date: Date, monthID: String, day: Int) {
        self.date = date
        self.monthID = monthID
        self.day = day
    }

    func clear() {
        date = nil
        monthID = nil
        day = nil
    }

    func selectedDay(inMonth id: String) -> Int? {
        monthID == id ? day : nil
    }
}

/// The week the displayed month folds to (feedback F4): the row that stays
/// under the weekday letters, and the week the strip shows once folded. Pages
/// read it in their body, so moving it rebinds nothing.
@MainActor
@Observable
final class HistoryStayWeek {
    private(set) var monthID: String?
    private(set) var row: Int?

    func set(monthID: String, row: Int) {
        self.monthID = monthID
        self.row = row
    }

    func clear() {
        monthID = nil
        row = nil
    }

    func row(inMonth id: String) -> Int? {
        monthID == id ? row : nil
    }
}

/// One month's week rows. It is a pure function of its model, the selection and
/// the staying week, so the pager can rebind a page without touching the store.
struct HistoryMonthPage: View, Equatable {
    let model: HistoryMonthModel
    let selection: HistoryDaySelection
    let stay: HistoryStayWeek
    let fold: HistoryFold
    /// Set only on the rebind that follows a correction, so a recycled page never animates.
    var changeAnimation: Animation?
    var onDayTap: ((Int) -> Void)?

    static func == (lhs: HistoryMonthPage, rhs: HistoryMonthPage) -> Bool {
        lhs.model == rhs.model && lhs.selection === rhs.selection && lhs.stay === rhs.stay && lhs.fold === rhs.fold
            && lhs.changeAnimation == rhs.changeAnimation
            && (lhs.onDayTap == nil) == (rhs.onDayTap == nil)
    }

    var body: some View {
        let selected = selection.selectedDay(inMonth: model.id)
        // A month that is not the displayed one rests on its own week until it is shown.
        let stayIndex = stay.row(inMonth: model.id) ?? model.restingWeek
        VStack(spacing: HistoryMonthMetrics.rowSpacing) {
            ForEach(model.weeks) { row in
                HistoryWeekRowView(
                    row: row,
                    monthID: model.id,
                    selectedDay: row.cells.contains { $0.day == selected } ? selected : nil,
                    onDayTap: onDayTap
                )
                .equatable()
            }
        }
        .animation(changeAnimation, value: model)
        .modifier(HistoryFoldWeeksLift(fold: fold, stayIndex: stayIndex))
        .padding(.top, HistoryMonthMetrics.clipOutsetTop)
        .padding(.bottom, HistoryMonthMetrics.selectionOutset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// One week for the folded strip (feedback F4). A week that crosses a month edge
/// is each month's own row, one over the other: their days sit in different
/// columns, and a run cut square at the edge meets its other half.
struct HistoryWeekPage: View, Equatable {
    struct Part: Equatable, Identifiable {
        let month: Date
        let monthID: String
        let row: HistoryWeekRow

        var id: String { monthID }
    }

    let parts: [Part]
    let selection: HistoryDaySelection
    let stay: HistoryStayWeek
    let fold: HistoryFold
    /// Set only on the rebind that follows a correction, so a recycled page never animates.
    var changeAnimation: Animation?
    var onDayTap: ((_ month: Date, _ day: Int) -> Void)?

    static func == (lhs: HistoryWeekPage, rhs: HistoryWeekPage) -> Bool {
        lhs.parts == rhs.parts && lhs.selection === rhs.selection && lhs.stay === rhs.stay && lhs.fold === rhs.fold
            && lhs.changeAnimation == rhs.changeAnimation
            && (lhs.onDayTap == nil) == (rhs.onDayTap == nil)
    }

    var body: some View {
        ZStack {
            ForEach(parts) { part in
                let selected = selection.selectedDay(inMonth: part.monthID)
                // The month under the strip draws its own days of this week. The
                // other month's days are new when a fold lands, so they fade in.
                let arrives = parts.count > 1 && part.monthID != stay.monthID
                HistoryWeekRowView(
                    row: part.row,
                    monthID: part.monthID,
                    selectedDay: part.row.cells.contains { $0.day == selected } ? selected : nil,
                    onDayTap: onDayTap.map { tap in { tap(part.month, $0) } }
                )
                .equatable()
                .opacity(arrives && !fold.showsWeek ? 0 : 1)
                .animation(arrives && fold.showsWeek ? .linear(duration: 0.15) : nil, value: fold.showsWeek)
            }
        }
        .animation(changeAnimation, value: parts)
        .padding(.top, HistoryMonthMetrics.clipOutsetTop)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// A week row is its own view so a fold (ENG-269) can slide and clip rows one by one.
struct HistoryWeekRowView: View, Equatable {
    let row: HistoryWeekRow
    let monthID: String
    /// The selected day when it sits in this row, nil otherwise.
    var selectedDay: Int?
    var onDayTap: ((Int) -> Void)?

    @Environment(\.locale) private var locale

    static func == (lhs: HistoryWeekRowView, rhs: HistoryWeekRowView) -> Bool {
        lhs.row == rhs.row && lhs.monthID == rhs.monthID && lhs.selectedDay == rhs.selectedDay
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
        let shape = HistoryRunShape(run: run)
        switch run.tone {
        case .done:
            shape.fill(PillieTheme.doneGreen)
        case .doneBefore:
            shape.fill(PillieTheme.sage)
        case .breakPast:
            shape.fill(PillieTheme.breakLavender)
        case .breakAhead:
            HistoryRunShape(run: run, outlineInset: 0.75)
                .stroke(PillieTheme.breakLavenderLine, style: Self.dash)
        case .faint, .plain, .missed:
            EmptyView()
        }
    }

    private static let dash = StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [4, 3.5])

    @ViewBuilder
    private func dayView(_ cell: HistoryDayCell) -> some View {
        let isSelected = cell.day == selectedDay
        let content = HistoryDayMark(cell: cell, isSelected: isSelected)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(cell.accessibilityLabel)

        if cell.isEditable, let onDayTap {
            dayButton(cell, isSelected: isSelected, label: content, onTap: onDayTap)
                .accessibilityHint(PillieLocalization.string("history.dayCorrection.accessibilityHint", locale: locale))
                .accessibilityIdentifier("historyEditableDay.\(monthID).\(cell.day)")
        } else if cell.isSelectable, let onDayTap {
            dayButton(cell, isSelected: isSelected, label: content, onTap: onDayTap)
                .accessibilityIdentifier("historyDay.\(monthID).\(cell.day)")
        } else {
            content
        }
    }

    private func dayButton(
        _ cell: HistoryDayCell,
        isSelected: Bool,
        label: some View,
        onTap: @escaping (Int) -> Void
    ) -> some View {
        Button {
            onTap(cell.day)
        } label: {
            label
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct HistoryDayMark: View {
    let cell: HistoryDayCell
    let isSelected: Bool

    var body: some View {
        ZStack {
            if isSelected {
                // The board's selected look: the day's colour in a 44 pt circle, a
                // 2 pt cream gap, then a 2 pt ink ring.
                Circle()
                    .fill(selectedFill)
                    .frame(width: HistoryMonthMetrics.circleSize, height: HistoryMonthMetrics.circleSize)
                Circle()
                    .strokeBorder(PillieTheme.bg, lineWidth: 2)
                    .frame(width: HistoryMonthMetrics.circleSize + 4, height: HistoryMonthMetrics.circleSize + 4)
                Circle()
                    .strokeBorder(PillieTheme.textPrimary, lineWidth: 2)
                    .frame(width: HistoryMonthMetrics.circleSize + 8, height: HistoryMonthMetrics.circleSize + 8)
            } else if cell.isToday {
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

    private var selectedFill: Color {
        switch cell.tone {
        case .missed: PillieTheme.amber
        case .done: PillieTheme.doneGreen
        case .doneBefore: PillieTheme.sage
        case .breakPast: PillieTheme.breakLavender
        case .faint, .plain, .breakAhead: .clear
        }
    }

    private var weight: PillieFontWeight {
        if cell.isToday { return .bold }
        if isSelected && cell.tone == .missed { return .semibold }
        switch cell.tone {
        case .done, .missed: return .semibold
        case .faint, .plain, .doneBefore, .breakPast, .breakAhead: return .medium
        }
    }

    private var color: Color {
        if cell.isToday { return PillieTheme.textPrimary }
        if isSelected && cell.tone == .missed { return .white }
        switch cell.tone {
        case .faint, .breakAhead: return PillieTheme.textFaint
        case .plain, .doneBefore: return PillieTheme.textSoft
        case .done: return PillieTheme.textPrimary
        case .missed: return PillieTheme.amberText
        case .breakPast: return PillieTheme.breakLavenderText
        }
    }
}

/// A fused run across whole columns, drawn left to right; SwiftUI mirrors it with
/// the row in right to left. Rounded ends unless the run carries on past the row's
/// edge; an outline leaves those cut ends open.
struct HistoryRunShape: Shape {
    let run: HistoryRun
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
            return path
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
        return path
    }
}
