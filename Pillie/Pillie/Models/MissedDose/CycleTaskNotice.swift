import Foundation

/// What the cycle card holds in its one slot above the hero (board 5): the white note asking
/// about a patch or ring task with no check-in, or the quiet row that stands in its place
/// after an answer or a late log, and which dashed steps a tap asks about again. Pure: Home
/// gathers the facts, this decides what is on show, and nothing here reads the store, the
/// clock or defaults.
struct CycleTaskNotice: Equatable {
    enum Shown: Equatable {
        case nothing
        case question(CycleTaskQuestion)
        /// She answered "Not": what was due and when, until midnight (board 5D).
        case answered(task: CycleTask, dueDay: Date)
        /// Logged late, until midnight (board 5E).
        case late(task: CycleTask, days: Int, dueDay: Date)
    }

    let shown: Shown
    /// Cycle days whose dashed step a tap asks again. Never the day already on show.
    let askableCycleDays: Set<Int>

    static let silent = CycleTaskNotice(shown: .nothing, askableCycleDays: [])

    /// Board 5G: while a new patch or ring question is up the card offers nothing of its own.
    /// Start new lives in the Cycle options menu, and the dish is not a button either.
    var hidesCardAction: Bool {
        guard case .question(let question) = shown else { return false }
        return question.followUp == .startNew
    }

    init(
        method: RoutineDialMethod,
        liveDay: Date,
        liveCycleDay: Int,
        knownFrom: Date,
        days: [Int: CycleTaskDay],
        askedCycleDay: Int?,
        now: Date,
        calendar: Calendar
    ) {
        let input = CycleTaskQuestionRules.Input(
            method: method,
            liveDay: liveDay,
            liveCycleDay: liveCycleDay,
            knownFrom: knownFrom,
            records: days.mapValues(\.record),
            calendar: calendar
        )
        let taskDays = CycleTaskQuestionRules.taskCycleDays(method: method)
        let slot = Self.slot(input: input, days: days, taskDays: taskDays, askedCycleDay: askedCycleDay, now: now)
        shown = slot.shown
        askableCycleDays = Set(taskDays.filter { cycleDay in
            cycleDay != slot.cycleDay
                && days[cycleDay]?.isDashed == true
                && CycleTaskQuestionRules.question(onCycleDay: cycleDay, input) != nil
        })
    }

    private init(shown: Shown, askableCycleDays: Set<Int>) {
        self.shown = shown
        self.askableCycleDays = askableCycleDays
    }

    /// The slot holds one thing: the task a tap asked about, then today's late log, then
    /// today's answer, then the question the rules ask on their own.
    private static func slot(
        input: CycleTaskQuestionRules.Input,
        days: [Int: CycleTaskDay],
        taskDays: [Int],
        askedCycleDay: Int?,
        now: Date
    ) -> (shown: Shown, cycleDay: Int?) {
        if let askedCycleDay, let question = CycleTaskQuestionRules.question(onCycleDay: askedCycleDay, input) {
            return (.question(question), askedCycleDay)
        }
        let calendar = input.calendar
        let today = calendar.startOfDay(for: now)
        let known = taskDays.reversed().compactMap { cycleDay -> TaskDay? in
            guard let day = days[cycleDay],
                  let task = CycleTaskQuestionRules.task(onCycleDay: cycleDay, method: input.method),
                  let dueDay = input.dueDay(onCycleDay: cycleDay) else { return nil }
            return TaskDay(cycleDay: cycleDay, task: task, dueDay: dueDay, day: day)
        }
        for entry in known {
            guard entry.task.copyGroup.lateKey != nil,
                  let caughtUpAt = entry.day.caughtUpAt,
                  calendar.startOfDay(for: caughtUpAt) == today,
                  let late = calendar.dateComponents([.day], from: entry.dueDay, to: today).day,
                  late >= 1 else { continue }
            return (.late(task: entry.task, days: late, dueDay: entry.dueDay), entry.cycleDay)
        }
        for entry in known {
            guard entry.day.answer == .saidMissed,
                  let answeredAt = entry.day.answeredAt,
                  calendar.startOfDay(for: answeredAt) == today else { continue }
            return (.answered(task: entry.task, dueDay: entry.dueDay), entry.cycleDay)
        }
        guard let question = CycleTaskQuestionRules.question(input) else { return (.nothing, nil) }
        return (.question(question), input.daysBack(to: question.dueDay).map { input.liveCycleDay - $0 })
    }

    private struct TaskDay {
        let cycleDay: Int
        let task: CycleTask
        let dueDay: Date
        let day: CycleTaskDay
    }
}

/// What the store knows about one of this cycle's task days. Home reads `PillDay.Status` into
/// `Reading` so SwiftData's vocabulary stays behind the store.
struct CycleTaskDay: Equatable {
    enum Reading: Equatable {
        case taken, missed, other

        init(_ status: PillDay.Status?) {
            switch status {
            case .taken: self = .taken
            case .missed: self = .missed
            case .upcoming, .breakDay, .noData, nil: self = .other
            }
        }
    }

    var reading = Reading.other
    var answer = MissedDoseAnswer.none
    var caughtUpAt: Date?
    /// When she tapped "Not", which only this session knows. A state that changed while the
    /// app was away is simply there, so an answer from an earlier session shows no row.
    var answeredAt: Date?

    var isDone: Bool { reading == .taken || caughtUpAt != nil }
    /// The cycle strip draws this day's step dashed: the store reads it missed and it was
    /// never logged late.
    var isDashed: Bool { reading == .missed && caughtUpAt == nil }

    var record: CycleTaskRecord { CycleTaskRecord(isDone: isDone, answer: answer) }
}

// MARK: - Board 5's words

extension CycleTaskQuestion {
    /// "Did you change your patch on Monday?"
    func text(calendar: Calendar, locale: Locale) -> String {
        dayPhrase(task.copyGroup.questionKey(dayWording), calendar: calendar, locale: locale)
    }

    /// "Yes, on Monday"
    func yes(calendar: Calendar, locale: Locale) -> String {
        dayPhrase(dayWording.yesKey, calendar: calendar, locale: locale)
    }

    /// "Not on Monday"
    func no(calendar: Calendar, locale: Locale) -> String {
        dayPhrase(dayWording.noKey, calendar: calendar, locale: locale)
    }

    var pageLabel: MissedDosePageLabel { task.pageLabel(due: dueDay) }

    private func dayPhrase(_ key: String, calendar: Calendar, locale: Locale) -> String {
        PillieLocalization.formatted(
            key,
            locale: locale,
            arguments: dayWording.cycleDayText(dueDay, calendar: calendar, locale: locale)
        )
    }
}

extension CycleTask {
    /// "Patch 3 was due Monday" (board 5D). `now` decides whether the day is a weekday or a date.
    func dueText(dueDay: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
        let wording = CycleTaskDayWording(dueDay: dueDay, now: now, calendar: calendar)
        let day = wording.cycleDayText(dueDay, calendar: calendar, locale: locale)
        let group = copyGroup
        guard case .patchChange(let number) = group else {
            return PillieLocalization.formatted(group.dueKey(wording), locale: locale, arguments: day)
        }
        return PillieLocalization.formatted(group.dueKey(wording), locale: locale, arguments: number, day)
    }

    /// "Changed 1 day late" (board 5E). Nil for the new patch, which has no catch-up window.
    func lateText(days: Int, locale: Locale) -> String? {
        copyGroup.lateKey.map { PillieLocalization.formatted($0, locale: locale, arguments: days) }
    }

    func pageLabel(due: Date) -> MissedDosePageLabel {
        switch self {
        case .patchChange(let number): .patch(number: number, due: due)
        case .patchOff: .patchOff(due: due)
        case .newPatch: .newPatch(due: due)
        case .ringOut: .ringOut(due: due)
        // A ring cycle's day 1 is a new ring from her view, so both put-ins read the same.
        case .ringIn, .newRing: .newRing(due: due)
        }
    }

    fileprivate var copyGroup: CycleTaskCopyGroup {
        switch self {
        case .patchChange(let number): .patchChange(number)
        case .patchOff: .patchOff
        case .newPatch: .newPatch
        case .ringOut: .ringOut
        case .ringIn, .newRing: .newRing
        }
    }
}

extension CycleTaskDayWording {
    /// The weekday's name while it still means one day, then the date.
    init(dueDay: Date, now: Date, calendar: Calendar) {
        let back = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: dueDay),
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        self = (0...CycleTaskQuestionRules.weekdayReach).contains(back) ? .weekday : .date
    }

    /// The day inside a sentence: "Monday", "lunedì", or "Dec 2" from the seventh day back.
    func dayText(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        switch self {
        case .weekday: Self.text(date, format: "EEEE", calendar: calendar, locale: locale)
        case .date: Self.localizedText(date, template: "MMMd", calendar: calendar, locale: locale)
        }
    }

    /// The day as the cycle card's own copy needs it. Nine locales (pl, cs, sk, hr, sl, ru,
    /// uk, fi, hu) cannot inflect a weekday that arrives in the nominative, so their
    /// questions open with the day: a standalone name, capitalized, never mid-sentence case.
    func cycleDayText(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        guard self == .weekday else { return dayText(date, calendar: calendar, locale: locale) }
        return Self.text(date, format: "cccc", calendar: calendar, locale: locale).capitalized(with: locale)
    }

    private static func text(_ date: Date, format: String, calendar: Calendar, locale: Locale) -> String {
        let formatter = formatter(calendar: calendar, locale: locale)
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    private static func localizedText(_ date: Date, template: String, calendar: Calendar, locale: Locale) -> String {
        let formatter = formatter(calendar: calendar, locale: locale)
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    private static func formatter(calendar: Calendar, locale: Locale) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        return formatter
    }

    fileprivate var yesKey: String {
        switch self {
        case .weekday: "missed_dose.cycle.yes.weekday"
        case .date: "missed_dose.cycle.yes.date"
        }
    }

    fileprivate var noKey: String {
        switch self {
        case .weekday: "missed_dose.cycle.no.weekday"
        case .date: "missed_dose.cycle.no.date"
        }
    }
}

extension RoutineDialMethod {
    /// The Cycle options row under Start new (board 5I).
    var cameOffMenuKey: String {
        switch self {
        case .patch: "missed_dose.menu.patch_came_off"
        case .ring: "missed_dose.menu.ring_came_out"
        }
    }

    /// The page that row opens: her patch or her ring, not one task.
    var missedDosePageLabel: MissedDosePageLabel {
        switch self {
        case .patch: .yourPatch
        case .ring: .yourRing
        }
    }
}

/// The five groups board 5 writes copy for. Each `.weekday` / `.date` pair exists because the
/// preposition before a weekday is not the one before a date in every language.
private enum CycleTaskCopyGroup: Equatable {
    case patchChange(Int)
    case patchOff
    case newPatch
    case newRing
    case ringOut

    func questionKey(_ wording: CycleTaskDayWording) -> String {
        switch (self, wording) {
        case (.patchChange, .weekday): "missed_dose.cycle.question.patch_change.weekday"
        case (.patchChange, .date): "missed_dose.cycle.question.patch_change.date"
        case (.patchOff, .weekday): "missed_dose.cycle.question.patch_off.weekday"
        case (.patchOff, .date): "missed_dose.cycle.question.patch_off.date"
        case (.newPatch, .weekday): "missed_dose.cycle.question.new_patch.weekday"
        case (.newPatch, .date): "missed_dose.cycle.question.new_patch.date"
        case (.newRing, .weekday): "missed_dose.cycle.question.new_ring.weekday"
        case (.newRing, .date): "missed_dose.cycle.question.new_ring.date"
        case (.ringOut, .weekday): "missed_dose.cycle.question.ring_out.weekday"
        case (.ringOut, .date): "missed_dose.cycle.question.ring_out.date"
        }
    }

    func dueKey(_ wording: CycleTaskDayWording) -> String {
        switch (self, wording) {
        case (.patchChange, .weekday): "missed_dose.cycle.due.patch_change.weekday"
        case (.patchChange, .date): "missed_dose.cycle.due.patch_change.date"
        case (.patchOff, .weekday): "missed_dose.cycle.due.patch_off.weekday"
        case (.patchOff, .date): "missed_dose.cycle.due.patch_off.date"
        case (.newPatch, .weekday): "missed_dose.cycle.due.new_patch.weekday"
        case (.newPatch, .date): "missed_dose.cycle.due.new_patch.date"
        case (.newRing, .weekday): "missed_dose.cycle.due.new_ring.weekday"
        case (.newRing, .date): "missed_dose.cycle.due.new_ring.date"
        case (.ringOut, .weekday): "missed_dose.cycle.due.ring_out.weekday"
        case (.ringOut, .date): "missed_dose.cycle.due.ring_out.date"
        }
    }

    var lateKey: String? {
        switch self {
        case .patchChange: "missed_dose.cycle.late.patch_change"
        case .patchOff: "missed_dose.cycle.late.patch_off"
        case .ringOut: "missed_dose.cycle.late.ring_out"
        case .newRing: "missed_dose.cycle.late.new_ring"
        // Cycle day 29 has no catch-up window, so a new patch is never logged late.
        case .newPatch: nil
        }
    }
}
