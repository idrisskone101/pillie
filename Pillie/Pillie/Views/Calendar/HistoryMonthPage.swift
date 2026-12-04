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
    /// The corner on a run's end that carries on into the next week or month.
    static let runCutCorner: CGFloat = 10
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
    var turn: HistoryMonthTurn?

    static func == (lhs: HistoryMonthPage, rhs: HistoryMonthPage) -> Bool {
        lhs.model == rhs.model && lhs.selection === rhs.selection && lhs.stay === rhs.stay && lhs.fold === rhs.fold
            && lhs.changeAnimation == rhs.changeAnimation
            && (lhs.onDayTap == nil) == (rhs.onDayTap == nil)
            && lhs.turn === rhs.turn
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
                    onDayTap: onDayTap,
                    turn: turn,
                    foldsInto: row.index == stayIndex ? fold : nil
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
    /// Draws only the other month's days, riding in over the month while it folds.
    var arrivalsOnly = false

    static func == (lhs: HistoryWeekPage, rhs: HistoryWeekPage) -> Bool {
        lhs.parts == rhs.parts && lhs.selection === rhs.selection && lhs.stay === rhs.stay && lhs.fold === rhs.fold
            && lhs.changeAnimation == rhs.changeAnimation
            && (lhs.onDayTap == nil) == (rhs.onDayTap == nil)
            && lhs.arrivalsOnly == rhs.arrivalsOnly
    }

    var body: some View {
        ZStack {
            ForEach(parts) { part in
                let selected = selection.selectedDay(inMonth: part.monthID)
                // The month under the strip draws its own days of this week. The
                // other month's days have no row there, so they ride in on their own layer.
                let arrives = parts.count > 1 && part.monthID != stay.monthID
                if !arrivalsOnly || arrives {
                    HistoryWeekRowView(
                        row: part.row,
                        monthID: part.monthID,
                        selectedDay: part.row.cells.contains { $0.day == selected } ? selected : nil,
                        onDayTap: onDayTap.map { tap in { tap(part.month, $0) } },
                        meetsOtherMonth: parts.count > 1
                    )
                    .equatable()
                    .modifier(HistoryFoldArrival(fold: fold, stayIndex: stay.row ?? 0, isActive: arrivalsOnly))
                }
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
    /// The month change under way, which draws this month's runs on or pulls them back.
    var turn: HistoryMonthTurn?
    /// The folded week draws the other month's days beside these, so a run cut at
    /// the month's edge carries straight on and shows no cut there.
    var meetsOtherMonth = false
    /// Set on the week the month folds to: the other month's days fade in beside
    /// it as the month folds, so a cut at the month's edge closes with them.
    var foldsInto: HistoryFold?

    @Environment(\.locale) private var locale

    static func == (lhs: HistoryWeekRowView, rhs: HistoryWeekRowView) -> Bool {
        lhs.row == rhs.row && lhs.monthID == rhs.monthID && lhs.selectedDay == rhs.selectedDay
            && (lhs.onDayTap == nil) == (rhs.onDayTap == nil)
            && lhs.turn === rhs.turn
            && lhs.meetsOtherMonth == rhs.meetsOtherMonth
            && lhs.foldsInto === rhs.foldsInto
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
                    HistoryRunView(run: run, monthID: monthID, turn: turn)
                }
            }
        }
    }

    @ViewBuilder
    private func dayView(_ cell: HistoryDayCell) -> some View {
        let isSelected = cell.day == selectedDay
        let run = row.runs.first { $0.startColumn <= cell.column && cell.column <= $0.endColumn }
        let lastColumn = CalendarMonthLayout.daysInWeek - 1
        // A cut shows at the row's edge always, and at the month's edge unless the other month is drawn beside it.
        let cutBefore = run.map { $0.opensBefore && $0.startColumn == cell.column } ?? false
        let cutAfter = run.map { $0.opensAfter && $0.endColumn == cell.column } ?? false
        let monthEdgeCut = (cutBefore && cell.column != 0) || (cutAfter && cell.column != lastColumn)
        let content = HistoryDayMark(
            cell: cell,
            isSelected: isSelected,
            opensLeading: cutBefore && (cell.column == 0 || !meetsOtherMonth),
            opensTrailing: cutAfter && (cell.column == lastColumn || !meetsOtherMonth),
            closingFold: monthEdgeCut && !meetsOtherMonth ? foldsInto : nil
        )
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

/// One run. It reads the month change itself, so a frame of a swipe redraws the
/// runs and nothing else in the row.
private struct HistoryRunView: View {
    let run: HistoryRun
    let monthID: String
    let turn: HistoryMonthTurn?

    var body: some View {
        let drawn = turn?.drawn(forMonth: monthID) ?? 1
        switch run.tone {
        case .done:
            HistoryRunShape(run: run, drawn: drawn).fill(PillieTheme.doneGreen)
        case .doneBefore:
            HistoryRunShape(run: run, drawn: drawn).fill(PillieTheme.sage)
        case .breakPast:
            HistoryRunShape(run: run, drawn: drawn).fill(PillieTheme.breakLavender)
        case .breakAhead:
            HistoryRunShape(run: run, outlineInset: 0.75, drawn: drawn)
                .stroke(PillieTheme.breakLavenderLine, style: Self.dash)
        case .faint, .plain, .missed:
            EmptyView()
        }
    }

    private static let dash = StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [4, 3.5])
}

/// The selected day's fill, cream gap and ink ring. On a cut at the month's seam the ring
/// leaves that side open and runs flush along the run; at the row's edge it closes.
private struct HistorySelectionMark: View {
    let fill: Color
    var leadingOpenness: CGFloat = 0
    var trailingOpenness: CGFloat = 0
    var leadingCutCorner: CGFloat = 0
    var trailingCutCorner: CGFloat = 0

    var body: some View {
        let shape = { (radius: CGFloat, isOutline: Bool) in
            HistorySelectionShape(
                radius: radius,
                leadingOpenness: leadingOpenness,
                trailingOpenness: trailingOpenness,
                leadingCutCorner: leadingCutCorner,
                trailingCutCorner: trailingCutCorner,
                isOutline: isOutline
            )
        }
        ZStack {
            shape(HistoryMonthMetrics.circleSize / 2, false).fill(fill)
            shape(HistoryMonthMetrics.circleSize / 2 + 1, true).stroke(PillieTheme.bg, lineWidth: 2)
            shape(HistoryMonthMetrics.circleSize / 2 + 3, true).stroke(PillieTheme.textPrimary, lineWidth: 2)
        }
    }
}

/// The open ring stretching closed into the full circle as the month folds, in
/// step with the other month's days arriving beside it. It reads the fold itself,
/// so a frame of the fold redraws this mark and nothing else in the row.
private struct HistoryClosingSelection: View {
    let fold: HistoryFold
    let fill: Color
    let opensLeading: Bool
    let opensTrailing: Bool
    let leadingCutCorner: CGFloat
    let trailingCutCorner: CGFloat

    var body: some View {
        let openness = 1 - HistoryFoldGeometry.arrivingDaysOpacity(at: fold.progress)
        HistorySelectionMark(
            fill: fill,
            leadingOpenness: opensLeading ? openness : 0,
            trailingOpenness: opensTrailing ? openness : 0,
            leadingCutCorner: leadingCutCorner,
            trailingCutCorner: trailingCutCorner
        )
    }
}

private struct HistoryDayMark: View {
    let cell: HistoryDayCell
    let isSelected: Bool
    /// The day sits on a run's cut end, where the run carries on into the next
    /// week or month. The selection goes square and open on that side.
    var opensLeading = false
    var opensTrailing = false
    /// Set when the open side is the month's edge on the week the month folds to:
    /// the other month's days fade in there, and the ring closes with them.
    var closingFold: HistoryFold?

    private var leadingCutCorner: CGFloat {
        cell.column == 0 ? HistoryMonthMetrics.runCutCorner : 0
    }

    private var trailingCutCorner: CGFloat {
        cell.column == CalendarMonthLayout.daysInWeek - 1 ? HistoryMonthMetrics.runCutCorner : 0
    }

    var body: some View {
        ZStack {
            if isSelected, let closingFold {
                HistoryClosingSelection(
                    fold: closingFold,
                    fill: selectedFill,
                    opensLeading: opensLeading,
                    opensTrailing: opensTrailing,
                    leadingCutCorner: leadingCutCorner,
                    trailingCutCorner: trailingCutCorner
                )
            } else if isSelected, opensLeading || opensTrailing {
                HistorySelectionMark(
                    fill: selectedFill,
                    leadingOpenness: opensLeading ? 1 : 0,
                    trailingOpenness: opensTrailing ? 1 : 0,
                    leadingCutCorner: leadingCutCorner,
                    trailingCutCorner: trailingCutCorner
                )
            } else if isSelected {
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

/// The selected day's mark, which can open on either side where a run is cut.
/// Each side has an openness. At 0 it is the round side of the usual circle. At 1
/// it is square and reaches the cell's edge, where the run is cut, and an outline
/// leaves it undrawn, as a run's outline does. In between, the side's lines draw
/// in, its corners round and its gap closes, so the ring stretches into the circle.
struct HistorySelectionShape: Shape {
    /// From the cell's centre to the curve and to the flat top and bottom.
    let radius: CGFloat
    var leadingOpenness: CGFloat = 0
    var trailingOpenness: CGFloat = 0
    /// The corner of the run's cut end on each side: rounded at the row's edge,
    /// square at the month's seam.
    var leadingCutCorner: CGFloat = 0
    var trailingCutCorner: CGFloat = 0
    var isOutline = false

    /// How far this ring sits outside the fill.
    private var outset: CGFloat { radius - HistoryMonthMetrics.circleSize / 2 }

    /// Grows a run's cut corner by how far this ring sits outside the fill.
    private func ringCorner(_ cutCorner: CGFloat) -> CGFloat {
        cutCorner > 0 ? cutCorner + outset : 0
    }

    /// The row's edge clips anything past it, so on a rounded cut every layer
    /// steps in until the ink line ends inside the edge, keeping one corner centre.
    private func edgeStep(_ cutCorner: CGFloat) -> CGFloat {
        cutCorner > 0 ? HistoryMonthMetrics.selectionOutset - outset : 0
    }

    private struct Side {
        /// Where the side stands.
        let x: CGFloat
        let corner: CGFloat
        /// The undrawn stretch in the middle of an outline's side.
        let gap: CGFloat
    }

    private func side(_ openness: CGFloat, round: CGFloat, cut: CGFloat, cutCorner: CGFloat) -> Side {
        let openness = min(max(openness, 0), 1)
        let corner = radius - (radius - ringCorner(cutCorner)) * openness
        return Side(
            x: round + (cut - round) * openness,
            corner: corner,
            // A rounded cut at the row's edge closes; an open side there reads as clipped.
            gap: isOutline && cutCorner == 0 ? 2 * (radius - corner) * openness : 0
        )
    }

    func path(in rect: CGRect) -> Path {
        let midY = rect.midY
        let top = midY - radius
        let bottom = midY + radius
        let lead = side(
            leadingOpenness, round: rect.midX - radius,
            cut: rect.minX + edgeStep(leadingCutCorner), cutCorner: leadingCutCorner
        )
        let trail = side(
            trailingOpenness, round: rect.midX + radius,
            cut: rect.maxX - edgeStep(trailingCutCorner), cutCorner: trailingCutCorner
        )

        var path = Path()
        // Up the leading side from its gap, across the top, down the trailing side,
        // back along the bottom and up to the gap again.
        path.move(to: CGPoint(x: lead.x, y: midY - lead.gap / 2))
        path.addLine(to: CGPoint(x: lead.x, y: top + lead.corner))
        path.addArc(
            center: CGPoint(x: lead.x + lead.corner, y: top + lead.corner),
            radius: lead.corner, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false
        )
        path.addLine(to: CGPoint(x: trail.x - trail.corner, y: top))
        path.addArc(
            center: CGPoint(x: trail.x - trail.corner, y: top + trail.corner),
            radius: trail.corner, startAngle: .degrees(270), endAngle: .degrees(360), clockwise: false
        )
        path.addLine(to: CGPoint(x: trail.x, y: midY - trail.gap / 2))
        if trail.gap > 0 {
            path.move(to: CGPoint(x: trail.x, y: midY + trail.gap / 2))
        }
        path.addLine(to: CGPoint(x: trail.x, y: bottom - trail.corner))
        path.addArc(
            center: CGPoint(x: trail.x - trail.corner, y: bottom - trail.corner),
            radius: trail.corner, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false
        )
        path.addLine(to: CGPoint(x: lead.x + lead.corner, y: bottom))
        path.addArc(
            center: CGPoint(x: lead.x + lead.corner, y: bottom - lead.corner),
            radius: lead.corner, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false
        )
        path.addLine(to: CGPoint(x: lead.x, y: midY + lead.gap / 2))
        if lead.gap == 0, trail.gap == 0 { path.closeSubpath() }
        return path
    }
}

/// A fused run across whole columns, drawn left to right; SwiftUI mirrors it with
/// the row in right to left. Rounded ends unless the run carries on past the row's
/// edge; an outline leaves those cut ends open.
struct HistoryRunShape: Shape {
    let run: HistoryRun
    var outlineInset: CGFloat = 0
    /// How much of the run is drawn from its first day, 0 to 1. A month that is
    /// arriving draws its runs on; one that is leaving pulls them back.
    var drawn: CGFloat = 1

    func path(in rect: CGRect) -> Path {
        guard drawn > 0 else { return Path() }
        let isCut = drawn < 1
        let opensAfter = run.opensAfter && !isCut
        let columnWidth = rect.width / CGFloat(CalendarMonthLayout.daysInWeek)
        let minX = CGFloat(run.startColumn) * columnWidth
            + (run.insetBefore ? HistoryMonthMetrics.runInset : 0)
            + (run.opensBefore ? 0 : outlineInset)
        let fullMaxX = CGFloat(run.endColumn + 1) * columnWidth
            - (run.insetAfter ? HistoryMonthMetrics.runInset : 0)
            - (opensAfter ? 0 : outlineInset)
        let maxX = minX + (fullMaxX - minX) * min(drawn, 1)
        let minY = rect.minY + outlineInset
        let maxY = rect.maxY - outlineInset
        let radius = (maxY - minY) / 2
        let isOutline = outlineInset > 0

        var path = Path()
        // A run just starting to draw is a dot growing on its first day.
        if isCut, maxX - minX < radius * 2 {
            let size = maxX - minX
            path.addEllipse(in: CGRect(x: minX, y: minY + radius - size / 2, width: size, height: size))
            return path
        }
        // A lone day on a narrow phone can be thinner than the row is tall.
        if maxX - minX < radius * 2 {
            path.addEllipse(in: CGRect(x: minX, y: minY, width: max(maxX - minX, 0), height: maxY - minY))
            return path
        }
        if !isOutline {
            // A cut at the row's edge rounds a little; one at the month's seam stays
            // square so it sits flush against the other month's run.
            let cutCorner = min(HistoryMonthMetrics.runCutCorner, radius)
            let lastColumn = CalendarMonthLayout.daysInWeek - 1
            let leadCorner = run.opensBefore ? (run.startColumn == 0 ? cutCorner : 0) : radius
            let trailCorner = opensAfter ? (run.endColumn == lastColumn ? cutCorner : 0) : radius
            path.move(to: CGPoint(x: minX + leadCorner, y: minY))
            path.addArc(tangent1End: CGPoint(x: maxX, y: minY), tangent2End: CGPoint(x: maxX, y: maxY), radius: trailCorner)
            path.addArc(tangent1End: CGPoint(x: maxX, y: maxY), tangent2End: CGPoint(x: minX, y: maxY), radius: trailCorner)
            path.addArc(tangent1End: CGPoint(x: minX, y: maxY), tangent2End: CGPoint(x: minX, y: minY), radius: leadCorner)
            path.addArc(tangent1End: CGPoint(x: minX, y: minY), tangent2End: CGPoint(x: maxX, y: minY), radius: leadCorner)
            path.closeSubpath()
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
        if opensAfter {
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
