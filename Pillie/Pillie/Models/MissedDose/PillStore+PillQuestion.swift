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
        return PillQuestionRules.question(
            log: pillQuestionLog(),
            lateStart: newPackLateStart,
            now: PillieClock.now,
            clock: reminderClock
        )
    }

    /// The day a new pack was due, while the card is asking whether it was started (ENG-320).
    /// Home's take button waits for the answer, so the pack starts on the day she names, and
    /// the card draws its day one on the due day (board 4E).
    var newPackQuestionDueDay: Date? {
        if case .newPack(let dueDay) = pillQuestion { return dueDay }
        return nil
    }

    var asksAboutNewPack: Bool { newPackQuestionDueDay != nil }

    /// The day a new pack was due when she answered that she did not start it then (board 4H).
    /// The card's line points back at the page until the pack starts.
    var newPackDueDayNotStarted: Date? {
        newPackDueDay.flatMap { missedDoseAnswer(on: $0) == .saidMissed ? $0 : nil }
    }

    /// The day the next pack was due, once that day has come and no pack was started on it.
    private var newPackDueDay: Date? {
        guard MissedDoseSwitch.isOn, pack.method == .pill, isRefillDue else { return nil }
        let dueDay = pack.nextPackDueDay()
        return dueDay <= today ? dueDay : nil
    }

    private var newPackLateStart: PillQuestionLateStart? {
        newPackDueDay.map {
            PillQuestionLateStart(dueDay: $0, isAnswered: missedDoseAnswer(on: $0) != .none)
        }
    }

    /// What a tap does on each hollow pill of the live pack (ENG-322, boards 3B and 3C), keyed
    /// by the day's index in the pack, the index space `HomePackProgress.missedDays` and
    /// `PackCardLayout` already use. A day missing from the map is inert.
    ///
    /// Only days the store reads as missed are in it, which is exactly the hollow set, so a
    /// day corrected in History to taken falls out on its own. A day History made missed is
    /// settled with no answer: the rules never asked about it, so neither does a tap.
    var hollowPillTaps: [Int: HollowPillTap] {
        guard MissedDoseSwitch.isOn, pack.method == .pill else { return [:] }
        let calendar = Calendar.current
        let today = self.today
        let elapsed = pack.elapsedCycleDays(on: today)
        let now = PillieClock.now
        let clock = reminderClock
        // The white note already asks about its whole run, so none of its days takes a tap.
        let asked: Set<Date> = if case .pills(let run) = pillQuestion {
            Set(pillQuestionDays(of: run, calendar: calendar))
        } else {
            []
        }
        var taps: [Int: HollowPillTap] = [:]
        for index in 0..<min(elapsed, pack.regimen.totalDays) {
            guard let day = calendar.date(byAdding: .day, value: index - elapsed, to: today),
                  statusForDate(day) == .missed,
                  !asked.contains(day),
                  let entry = pillQuestionDay(on: day),
                  let pill = entry.pill else { continue }
            switch entry.standing {
            case .settled where missedDoseAnswer(on: day) == .saidMissed:
                taps[index] = .openPage(number: pill, day: day)
            case .open:
                guard let closes = clock.deadline(for: day), now >= closes else { continue }
                taps[index] = .askAgain(PillQuestionRules.question(pill: pill, on: day, now: now, clock: clock))
            default:
                continue
            }
        }
        return taps
    }

    /// True while every pill in the run still reads as one she said she missed (ENG-322). The
    /// line that run leaves on the card makes that claim, so a day corrected in History takes
    /// the line away rather than letting it say something the day no longer supports.
    func saidMissed(_ run: PillQuestionRun, calendar: Calendar = .current) -> Bool {
        pillQuestionDays(of: run, calendar: calendar).allSatisfy { day in
            statusForDate(day) == .missed && missedDoseAnswer(on: day) == .saidMissed
        }
    }

    /// One entry per day from `pillQuestionLookback` days back to today. Home reads it many
    /// times an update (the question, the new pack day, the hollow pills, each card), so it
    /// is kept until a snapshot, a day record, the day or the calendar changes. The key reads
    /// the observed values, so a view that reads the log still redraws when they move.
    func pillQuestionLog(calendar: Calendar = .current) -> [PillQuestionDay] {
        let key = PillQuestionLogKey(
            generation: snapshotGeneration,
            dayRecords: dayRecordsRevision,
            protocolChange: protocolChangeVersion,
            today: today,
            appActivated: appActivatedDate,
            calendar: calendar
        )
        if let memo = pillQuestionLogMemo, memo.key == key { return memo.log }
        let log = buildPillQuestionLog(today: key.today, calendar: calendar)
        pillQuestionLogMemo = (key, log)
        return log
    }

    private func buildPillQuestionLog(today: Date, calendar: Calendar) -> [PillQuestionDay] {
        (0...Self.pillQuestionLookback).compactMap { back in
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

    /// "Yes, on Sunday" (board 4F): the pack starts on the day it was due, so every day from
    /// that day to yesterday reads taken and today is the pill that follows. Each day takes
    /// the History correction path, as "Took it" does, so the streak and the garden count
    /// them and no check-in time is invented.
    func answerNewPackQuestion(startedOn dueDay: Date, calendar: Calendar = .current) {
        let days = calendar.dateComponents([.day], from: dueDay, to: today).day ?? 0
        guard days > 0 else { return }
        startNewPack(on: dueDay)
        for passed in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: passed, to: dueDay) else { continue }
            correctPastDay(on: day, to: .taken)
            recordMissedDoseAnswer(.saidTaken, on: day)
        }
    }

    /// "Not on Sunday" (board 4G): the due day is kept and answered, and the pack starts on
    /// the day pill 1 is checked in. The card opens the page, not this.
    func answerNewPackQuestion(notStartedOn dueDay: Date) {
        recordMissedDoseAnswer(.saidMissed, on: dueDay)
    }

    /// The days the run's pills were due: the newest is `run.day`, the rest one day apart.
    private func pillQuestionDays(of run: PillQuestionRun, calendar: Calendar = .current) -> [Date] {
        (0..<run.pills.count).compactMap { calendar.date(byAdding: .day, value: -$0, to: run.day) }
    }
}

/// What the pill question's log was built from. Any change rebuilds it.
struct PillQuestionLogKey: Equatable {
    let generation: Int
    let dayRecords: Int
    let protocolChange: Int
    let today: Date
    let appActivated: Date?
    let calendar: Calendar
}
