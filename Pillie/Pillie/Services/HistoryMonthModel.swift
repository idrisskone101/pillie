import Foundation

struct HistoryMonthModel: Equatable {
    let id: String
    let weeks: [HistoryWeekRow]
    let doneCount: Int
    let missedCount: Int
    /// The week a folded month shows when no day is selected (ENG-269): this week,
    /// or the week nearest today, the last of a past month and the first of a coming one.
    let restingWeek: Int

    static let empty = HistoryMonthModel(id: "", weeks: [], doneCount: 0, missedCount: 0, restingWeek: 0)

    func weekIndex(holdingDay day: Int?) -> Int? {
        guard let day else { return nil }
        return weeks.first { row in row.cells.contains { $0.day == day } }?.index
    }
}

/// How one History day is drawn. What counts as done, missed or break comes from
/// `PillScheduleSnapshot`; this only decides the drawing.
enum HistoryDayTone: Equatable {
    /// No schedule owns the day: before pill 1.
    case faint
    /// Nothing to colour: a day ahead, today before check-in, a patch or ring day with no task.
    case plain
    case done
    /// Backfilled as taken before Pillie tracked the pack (ENG-256 pale green).
    case doneBefore
    case missed
    case breakPast
    case breakAhead

    var fuses: Bool {
        switch self {
        case .done, .doneBefore, .breakPast, .breakAhead: true
        case .faint, .plain, .missed: false
        }
    }

    static func resolve(snapshot: PillScheduleSnapshot?, relation: CalendarDayRelation) -> HistoryDayTone {
        guard let snapshot else { return .faint }
        let tone = methodTone(snapshot: snapshot, relation: relation)
        // A done day before Pillie tracked the pack was backfilled, not checked in.
        let firstLiveDay = snapshot.pack.firstLiveDay.map { Calendar.current.startOfDay(for: $0) }
        if tone == .done, let firstLiveDay, snapshot.date < firstLiveDay { return .doneBefore }
        return tone
    }

    private static func methodTone(snapshot: PillScheduleSnapshot, relation: CalendarDayRelation) -> HistoryDayTone {
        guard snapshot.hasScheduleContext else { return .faint }
        if snapshot.isPassiveActive, relation != .future {
            // Past the cycle's last day with no new one started, nothing is tracked.
            if snapshot.pack.elapsedCycleDays(on: snapshot.date) >= snapshot.pack.cycleLength { return .faint }
            // After a missed or skipped put-on, nothing says it is on.
            if snapshot.isLapsedWear { return .plain }
        }
        let presentation = CalendarDayPresentation.resolve(
            snapshot: snapshot,
            fallbackMethod: snapshot.pack.method,
            relation: relation
        )
        switch snapshot.pack.method {
        case .patch:
            switch presentation.patchStyle {
            case .changedTaken, .patchApplied: return .done
            case .changedMissed: return .missed
            case .offWeek: return relation == .past ? .breakPast : .breakAhead
            case .plannedOffWeek: return .breakAhead
            case .invalid: return .faint
            case .neutral, .plannedApplied, .changedUpcoming, .plannedChange: return .plain
            }
        case .ring:
            switch presentation.ringStyle {
            case .inserted, .reinserted: return .done
            case .missed: return .missed
            case .ringFree: return relation == .past ? .breakPast : .breakAhead
            case .plannedRingFree: return .breakAhead
            case .invalid: return .faint
            case .neutral, .plannedInserted, .plannedReinserted: return .plain
            }
        case .pill:
            // A coming sugar pill still reads as due, but it belongs to the break week.
            if relation == .future {
                return snapshot.isBreak ? .breakAhead : .plain
            }
            // A logged sugar pill stays in the break week's lavender: green is for doses that count.
            if snapshot.isBreak, snapshot.status == .taken {
                return relation == .past ? .breakPast : .breakAhead
            }
            switch snapshot.status {
            case .taken:
                return .done
            case .missed:
                return .missed
            case .noData:
                return .faint
            case .breakDay, .upcoming, nil:
                if presentation.isBreakDay { return relation == .past ? .breakPast : .breakAhead }
                return .plain
            }
        }
    }
}

struct HistoryDayCell: Equatable, Identifiable {
    enum Marker: Equatable {
        case patchChange
        case ringChange
    }

    let day: Int
    let column: Int
    let tone: HistoryDayTone
    let isToday: Bool
    let marker: Marker?
    let isEditable: Bool
    let accessibilityLabel: String

    var id: Int { day }

    /// Today never fuses into a run: it is drawn as its own circle in a ring.
    var fusesIntoRun: Bool { tone.fuses && !isToday }

    /// Days before pill 1 stay inert (ENG-256); every other day opens in the day card.
    var isSelectable: Bool { isToday || tone != .faint }

    /// A cell that draws its own 44 pt circle, so a neighbouring run keeps a gap from it.
    var drawsCircle: Bool { isToday || tone == .missed }
}

/// One fused capsule inside a week row. Columns are reading order: 0 is the
/// leading edge, so right to left flips with the row.
struct HistoryRun: Equatable, Identifiable {
    let tone: HistoryDayTone
    let startColumn: Int
    let endColumn: Int
    /// The run continues past the row's edge on this side, so that end is cut square.
    let opensBefore: Bool
    let opensAfter: Bool
    /// A 3 pt gap from the shape drawn in the next column.
    let insetBefore: Bool
    let insetAfter: Bool

    var id: Int { startColumn }
}

struct HistoryWeekRow: Equatable, Identifiable {
    let index: Int
    let cells: [HistoryDayCell]
    let runs: [HistoryRun]

    var id: Int { index }
}

extension HistoryMonthModel {
    struct DayInput {
        let tone: HistoryDayTone
        let isToday: Bool
        let marker: HistoryDayCell.Marker?
        let isEditable: Bool
        let accessibilityLabel: String
        let countsAsDone: Bool
        let countsAsMissed: Bool
    }

    /// Lays a month out in week rows and fuses runs. `days[d - 1]` is day `d`;
    /// `toneBefore` and `toneAfter` are the days just outside the month, so a run
    /// that carries on into the next month is cut square at the edge.
    static func layout(
        id: String,
        days: [DayInput],
        firstColumn: Int,
        toneBefore: HistoryDayTone?,
        toneAfter: HistoryDayTone?,
        isAhead: Bool = false
    ) -> HistoryMonthModel {
        let daysInWeek = CalendarMonthLayout.daysInWeek
        let weekCount = CalendarMonthLayout.weekCount(daysInMonth: days.count, firstWeekdayOffset: firstColumn)
        var weeks: [HistoryWeekRow] = []
        weeks.reserveCapacity(weekCount)

        for week in 0..<weekCount {
            var cells: [HistoryDayCell] = []
            cells.reserveCapacity(daysInWeek)
            for column in 0..<daysInWeek {
                let day = week * daysInWeek + column - firstColumn + 1
                guard days.indices.contains(day - 1) else { continue }
                let input = days[day - 1]
                cells.append(HistoryDayCell(
                    day: day,
                    column: column,
                    tone: input.tone,
                    isToday: input.isToday,
                    marker: input.marker,
                    isEditable: input.isEditable,
                    accessibilityLabel: input.accessibilityLabel
                ))
            }
            weeks.append(HistoryWeekRow(
                index: week,
                cells: cells,
                runs: runs(in: cells, days: days, toneBefore: toneBefore, toneAfter: toneAfter)
            ))
        }

        return HistoryMonthModel(
            id: id,
            weeks: weeks,
            doneCount: days.count(where: \.countsAsDone),
            missedCount: days.count(where: \.countsAsMissed),
            restingWeek: weeks.first { row in row.cells.contains(where: \.isToday) }?.index
                ?? restingWeek(withoutToday: weeks, isAhead: isAhead)
        )
    }

    /// An edge row is shared with the next or previous month and can be this week,
    /// so a month without today folds onto a week made only of its own days.
    private static func restingWeek(withoutToday weeks: [HistoryWeekRow], isAhead: Bool) -> Int {
        let full = weeks.filter { $0.cells.count == CalendarMonthLayout.daysInWeek }
        let row = isAhead ? (full.first ?? weeks.first) : (full.last ?? weeks.last)
        return row?.index ?? 0
    }

    private static func runs(
        in cells: [HistoryDayCell],
        days: [DayInput],
        toneBefore: HistoryDayTone?,
        toneAfter: HistoryDayTone?
    ) -> [HistoryRun] {
        var byColumn: [HistoryDayCell?] = Array(repeating: nil, count: CalendarMonthLayout.daysInWeek)
        for cell in cells { byColumn[cell.column] = cell }

        func fusedTone(ofDay day: Int) -> HistoryDayTone? {
            if day < 1 { return toneBefore }
            if day > days.count { return toneAfter }
            let input = days[day - 1]
            return input.tone.fuses && !input.isToday ? input.tone : nil
        }

        var runs: [HistoryRun] = []
        var index = 0
        while index < cells.count {
            let first = cells[index]
            guard first.fusesIntoRun else {
                index += 1
                continue
            }
            var last = first
            while index + 1 < cells.count,
                  cells[index + 1].fusesIntoRun,
                  cells[index + 1].tone == first.tone,
                  cells[index + 1].column == last.column + 1 {
                index += 1
                last = cells[index]
            }
            index += 1

            let before = first.column > 0 ? byColumn[first.column - 1] : nil
            let after = last.column + 1 < byColumn.count ? byColumn[last.column + 1] : nil
            runs.append(HistoryRun(
                tone: first.tone,
                startColumn: first.column,
                endColumn: last.column,
                opensBefore: fusedTone(ofDay: first.day - 1) == first.tone,
                opensAfter: fusedTone(ofDay: last.day + 1) == first.tone,
                insetBefore: before.map { $0.drawsCircle || $0.fusesIntoRun } ?? false,
                insetAfter: after.map { $0.drawsCircle || $0.fusesIntoRun } ?? false
            ))
        }
        return runs
    }
}
