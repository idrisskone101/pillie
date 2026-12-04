#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// November 2026 as on the "A2 · Touch, refined" board: Sunday start, so the 1st
/// sits in column 0. Pills 4 and 10 missed, today the 17th, break 22 to 28.
struct HistoryMonthModelTests {
    private typealias Tone = HistoryDayTone

    private func november(
        tones: [Int: Tone],
        today: Int = 17,
        firstColumn: Int = 0,
        toneBefore: Tone? = nil,
        toneAfter: Tone? = nil
    ) -> HistoryMonthModel {
        let days = (1...30).map { day in
            let tone = tones[day] ?? .plain
            return HistoryMonthModel.DayInput(
                tone: tone,
                isToday: day == today,
                marker: nil,
                isEditable: false,
                accessibilityLabel: "\(day)",
                countsAsDone: tone == .done || tone == .doneBefore,
                countsAsMissed: tone == .missed
            )
        }
        return HistoryMonthModel.layout(
            id: "2026-11",
            days: days,
            firstColumn: firstColumn,
            toneBefore: toneBefore,
            toneAfter: toneAfter
        )
    }

    private var boardTones: [Int: Tone] {
        var tones: [Int: Tone] = [:]
        for day in 1...16 { tones[day] = .done }
        tones[4] = .missed
        tones[10] = .missed
        for day in 22...28 { tones[day] = .breakAhead }
        return tones
    }

    private func spans(_ row: HistoryWeekRow) -> [String] {
        row.runs.map { run in
            "\(run.tone) \(run.startColumn)-\(run.endColumn)"
                + (run.opensBefore ? " open<" : "")
                + (run.opensAfter ? " open>" : "")
                + (run.insetBefore ? " gap<" : "")
                + (run.insetAfter ? " gap>" : "")
        }
    }

    @Test func boardMonthFusesDoneDaysPerWeekRow() {
        let model = november(tones: boardTones)

        #expect(model.weeks.count == 5)
        #expect(spans(model.weeks[0]) == ["done 0-2 gap>", "done 4-6 open> gap<"])
        #expect(spans(model.weeks[1]) == ["done 0-1 open< gap>", "done 3-6 open> gap<"])
        #expect(spans(model.weeks[2]) == ["done 0-1 open< gap>"])
        #expect(spans(model.weeks[3]) == ["breakAhead 0-6"])
        #expect(spans(model.weeks[4]) == [])
        #expect(model.doneCount == 14)
        #expect(model.missedCount == 2)
    }

    @Test func aFoldedMonthRestsOnThisWeek() {
        let model = november(tones: boardTones)

        #expect(model.restingWeek == 2)
        #expect(model.weekIndex(holdingDay: 10) == 1)
        #expect(model.weekIndex(holdingDay: 30) == 4)
        #expect(model.weekIndex(holdingDay: nil) == nil)
    }

    @Test func aFoldedMonthWithoutTodayRestsOnTheWeekNearestToday() {
        let days = (1...30).map { day in
            HistoryMonthModel.DayInput(
                tone: .plain, isToday: false, marker: nil, isEditable: false,
                accessibilityLabel: "\(day)", countsAsDone: false, countsAsMissed: false
            )
        }
        let past = HistoryMonthModel.layout(id: "2026-11", days: days, firstColumn: 0, toneBefore: nil, toneAfter: nil)
        let ahead = HistoryMonthModel.layout(id: "2026-11", days: days, firstColumn: 0, toneBefore: nil, toneAfter: nil, isAhead: true)

        #expect(past.restingWeek == 3)
        #expect(ahead.restingWeek == 0)
    }

    @Test func aMonthWithoutTodayNeverRestsOnARowItSharesWithAnotherMonth() {
        let days = (1...31).map { day in
            HistoryMonthModel.DayInput(
                tone: .plain, isToday: false, marker: nil, isEditable: false,
                accessibilityLabel: "\(day)", countsAsDone: false, countsAsMissed: false
            )
        }
        // December 2026 starts on a Tuesday: its first row is November 29 to December 5.
        let ahead = HistoryMonthModel.layout(id: "2026-12", days: days, firstColumn: 2, toneBefore: nil, toneAfter: nil, isAhead: true)
        let past = HistoryMonthModel.layout(id: "2026-12", days: days, firstColumn: 2, toneBefore: nil, toneAfter: nil)

        #expect(ahead.restingWeek == 1)
        #expect(ahead.weeks[1].cells.map(\.day) == Array(6...12))
        #expect(past.restingWeek == 3)
        #expect(past.weeks[3].cells.map(\.day) == Array(20...26))
    }

    @Test func todayIsNeverPartOfARun() {
        var tones = boardTones
        tones[17] = .done
        let row = november(tones: tones).weeks[2]

        #expect(spans(row) == ["done 0-1 open< gap>"])
        #expect(row.cells.first { $0.day == 17 }?.fusesIntoRun == false)
    }

    @Test func paleAndFullGreenStaySeparateRuns() {
        var tones: [Int: Tone] = [:]
        for day in 9...16 { tones[day] = .doneBefore }
        for day in 17...23 { tones[day] = .done }
        let row = november(tones: tones, today: 24).weeks[2]

        #expect(spans(row) == ["doneBefore 0-1 open< gap>", "done 2-6 open> gap<"])
    }

    @Test func runCutSquareWhereItCarriesIntoTheNextMonth() {
        let model = november(tones: [30: .breakAhead], toneAfter: .breakAhead)

        #expect(spans(model.weeks[4]) == ["breakAhead 1-1 open>"])
    }

    @Test func mondayStartMovesTheFirstToColumnSix() {
        let model = november(tones: boardTones, firstColumn: 6)

        #expect(model.weeks.count == 6)
        #expect(model.weeks[0].cells.map(\.column) == [6])
        #expect(spans(model.weeks[0]) == ["done 6-6 open>"])
    }
}
#endif
