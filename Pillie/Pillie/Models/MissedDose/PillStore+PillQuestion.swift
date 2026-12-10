import Foundation

/// ENG-318: the pill log as `PillQuestionRules` reads it, and her answers written back.
extension PillStore {
    /// How far back the log reaches. The newest run is at most 7 pills, and a break week or a
    /// pack change can sit between it and today, so four weeks always holds it.
    static let pillQuestionLookback = 28

    /// The question Home's pill card asks now, or `.none`. Always `.none` with the switch off
    /// or on a patch or ring routine.
    var pillQuestion: PillQuestion {
        guard MissedDoseSwitch.isOn, pack.method == .pill else { return .none }
        return PillQuestionRules.question(log: pillQuestionLog(), now: PillieClock.now, clock: reminderClock)
    }

    /// One entry per day from `pillQuestionLookback` days back to today.
    func pillQuestionLog(calendar: Calendar = .current) -> [PillQuestionDay] {
        let today = self.today
        return (0...Self.pillQuestionLookback).compactMap { back in
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            return pillQuestionDay(on: day)
        }
    }

    private func pillQuestionDay(on day: Date) -> PillQuestionDay? {
        guard let snapshot = scheduleSnapshot(for: day) else { return nil }
        let packDay = snapshot.pack.regimen.day(atIndex: snapshot.cycleDayIndex)
        let isHormoneDose = packDay.kind == .active && snapshot.dueAction?.type.enforcesAdherence == true
        let isBeforeInstall = appActivatedDate.map { day < Calendar.current.startOfDay(for: $0) } ?? false
        let standing: PillQuestionDay.Standing = if !isHormoneDose || isBeforeInstall {
            .silent
        } else if missedDoseAnswer(on: day) != .none {
            .settled
        } else {
            switch snapshot.status {
            // A check-in leaves its time. A History fix, setup or a cycle-day edit leaves none.
            case .taken?: checkedInAt(on: day) == nil ? .settled : .checkedIn
            // No record: nothing was logged. A missed record is a History correction.
            case .missed?: hasDayRecord(on: day) ? .settled : .open
            default: .silent
            }
        }
        return PillQuestionDay(
            day: snapshot.date,
            packID: snapshot.pack.id,
            pill: isHormoneDose ? packDay.number : nil,
            standing: standing
        )
    }

    /// "Took it": each day becomes taken through the History correction path, so the streak
    /// and the garden come back the way a History fix brings them back. Then the answer is kept.
    func answerPillQuestion(tookThem run: PillQuestionRun) {
        for day in pillQuestionDays(of: run) {
            correctPastDay(on: day, to: .taken)
            recordMissedDoseAnswer(.saidTaken, on: day)
        }
    }

    /// "Missed it": every pill in the run keeps its missed day and is answered.
    func answerPillQuestion(missed run: PillQuestionRun) {
        for day in pillQuestionDays(of: run) {
            recordMissedDoseAnswer(.saidMissed, on: day)
        }
    }

    /// The days the run's pills were due: the newest is `run.day`, the rest one day apart.
    private func pillQuestionDays(of run: PillQuestionRun, calendar: Calendar = .current) -> [Date] {
        (0..<run.pills.count).compactMap { calendar.date(byAdding: .day, value: -$0, to: run.day) }
    }
}
