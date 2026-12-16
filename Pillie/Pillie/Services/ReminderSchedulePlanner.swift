//
//  ReminderSchedulePlanner.swift
//  Pillie
//

import Foundation

struct ReminderSchedulePlanner {
    static let maxPendingReminders = 64
    /// Due days that get a base reminder. Only an app launch or a background
    /// refresh replans, so the queue must outlast a user who stops opening the
    /// app: a month covers any Reverse Trial, which a hard paywall cuts at
    /// expiry (ENG-176).
    static let baseReminderCount = 30
    /// Due days nearest now that also carry Plus follow-ups, kept short so the
    /// whole plan stays well under the 64-request limit.
    static let followUpDayCount = 2
    static let dueScanLimit = 120
    static let catchupDelayMinutes = 1
    /// The streak is named only in its first week: the first reminders after
    /// onboarding (ENG-168).
    static let streakReminderRange = 1...6
    /// One row per Reverse Trial notice (#168 / ADR 0007). `day` names the
    /// request id, copy, and analytics value. Fire times are counted back from
    /// `ReverseTrialClock.expiryMoment`, not forward from the grant, so a
    /// active-day trial whose break slides expiry moves the notices
    /// with it. Day 15 is the
    /// expiry-day notice: expiry is local midnight starting the first day
    /// without access, so 10:00 that day is the morning the wall appears. The
    /// hours are decoupled from the user's Due Action Reminder time so an
    /// informational notice never stacks on an action reminder.
    struct TrialNoticeSlot {
        let day: Int
        let calendarDaysBeforeExpiry: Int
        let hour: Int
    }

    static let trialNoticeSlots = [
        TrialNoticeSlot(day: 10, calendarDaysBeforeExpiry: 5, hour: 20),
        TrialNoticeSlot(day: 13, calendarDaysBeforeExpiry: 2, hour: 20),
        TrialNoticeSlot(day: 15, calendarDaysBeforeExpiry: 0, hour: 10),
    ]

    enum DueReminderKind: String {
        case base
        case retry
        /// The pack is over and the next one has not been started: one nudge a
        /// day, with no follow-ups.
        case newPack
    }

    /// The reminder to start a new pack once the last one is over
    /// (Settings, Supply reminder).
    struct NewPackNudge: Codable, Equatable {
        /// How often and for how long, as the one choice Settings offers.
        enum Cadence: String, Codable, CaseIterable {
            case once
            case dailyForThreeDays
            case dailyForAWeek
            case everyOtherDayForAWeek

            /// Days from one nudge to the next.
            var everyDays: Int { self == .everyOtherDayForAWeek ? 2 : 1 }

            /// Days past the pack's end after which Pillie goes quiet.
            var forDays: Int {
                switch self {
                case .once: 1
                case .dailyForThreeDays: 3
                case .dailyForAWeek, .everyOtherDayForAWeek: 7
                }
            }
        }

        var isEnabled = true
        var cadence = Cadence.dailyForThreeDays

        /// Whether a nudge lands this many days after the pack ran out.
        func fires(daysPastPackEnd: Int) -> Bool {
            isEnabled && daysPastPackEnd < cadence.forDays && daysPastPackEnd % cadence.everyDays == 0
        }
    }

    /// Days since the pack ran out, or nil while it is still running. The
    /// ring's day 29 still belongs to its cycle: logging the new ring there
    /// starts the next cycle, so it runs out a day later (`PillStore.isRefillDue`).
    static func daysPastPackEnd(_ day: Date, pack: PillPack, calendar: Calendar) -> Int? {
        let past = pack.elapsedCycleDays(on: day, calendar: calendar) - newPackDueIndex(pack)
        return past >= 0 ? past : nil
    }

    private static func newPackDueIndex(_ pack: PillPack) -> Int {
        max(1, pack.cycleLength) + (pack.method == .ring ? 1 : 0)
    }

    /// One action for each day the nudge fires once the pack ran out. Past its
    /// end the engine's schedule wraps into a cycle nobody started, where a
    /// patch or ring has nothing due for weeks, so the nudge days come from here.
    private static func newPackActions(
        from scheduleDay: Date,
        pack: PillPack,
        nudge: NewPackNudge,
        calendar: Calendar
    ) -> [DoseScheduleAction] {
        let today = calendar.startOfDay(for: scheduleDay)
        let pastToday = pack.elapsedCycleDays(on: today, calendar: calendar) - newPackDueIndex(pack)
        let type: PillDay.ActionType = switch pack.method {
        case .pill: .pillActive
        case .patch: .patchChange
        case .ring: .ringInsert
        }
        return (0..<nudge.cadence.forDays)
            .filter { $0 >= pastToday && nudge.fires(daysPastPackEnd: $0) }
            .compactMap { past in
                calendar.date(byAdding: .day, value: past - pastToday, to: today).map { day in
                    DoseScheduleAction(date: day, type: type, method: pack.method, cycleDay: 1, cycleLength: pack.cycleLength)
                }
            }
    }

    struct Input {
        let now: Date
        /// Live dose day (24-hour reminder window). Supply and cycle-transition
        /// planning, and due-action catch-up, use this — not civil midnight.
        let scheduleDay: Date
        let pack: PillPack
        let reminderHour: Int
        let reminderMinute: Int
        let autoReminderIntervalMinutes: Int
        let autoReminderRetryLimit: Int
        let refillReminderThresholdDays: Int
        let patchRestockReminderThresholdPatches: Int
        let candidateDueActions: [DoseScheduleAction]
        let statusByEpochDay: [Int: PillDay.Status]
        /// Whether Smart Reminders (Auto-Reminder Retry) apply.
        /// Mirrors the `pillie_plus` entitlement. When false, the effective retry
        /// limit is forced to 0, so a free user gets exactly one Due Action
        /// Reminder. The stored Interval/Retry Limit settings are never mutated —
        /// gating happens here, not in storage. See ADR 0004.
        let smartRemindersEnabled: Bool
        /// Whether the free Cycle Transition Notice is planned (#123). Defaults ON in
        /// Settings. This is NOT a Smart Reminders / Pillie+ perk — it is a free,
        /// informational notice and is deliberately independent of
        /// `smartRemindersEnabled`.
        let cycleTransitionEnabled: Bool
        /// Whether the supply reminder is planned (Settings, Supply reminder).
        var supplyReminderEnabled: Bool = true
        var newPackNudge = NewPackNudge()
        /// The Reverse Trial grant moment, if any (ADR 0007). Drives the day-10/13
        /// expiry warnings and the day-15 expiry-day notice (#168); `nil` when no
        /// trial was ever granted.
        let trialGrantDate: Date?
        /// The time zone the trial was granted in, when it was recorded.
        var trialGrantZone: String? = nil
        /// The raw Plus entitlement — NOT `hasPlusAccess`, which is true during the
        /// trial itself. Entitled users get no trial notices: a mid-trial purchase
        /// replans and the pending notices fall out as stale.
        let hasEntitlement: Bool
        /// Picks the trial notice copy: blocking-specific lines only make sense
        /// once the user has chosen apps to block.
        var trialCohort: TrialEndPaywallCohort = .reminderOnly
        /// Whether reminders continue after the trial. Only legacy
        /// (grandfathered) terms keep daily reminders free; hard-paywall
        /// reminders stop at trial expiry and the notices never promise them.
        var trialEndTerms: TrialEndAccessTerms = .hardPaywall
        /// `PillStore.currentStreak`: the run of taken due days before the
        /// nearest untaken one, i.e. what that day's reminder protects (ENG-168).
        var currentStreak: Int = 0
        /// Post-expiry win-back inputs (ENG-173). `nil` plans none and keeps
        /// the day-15 expiry-day notice.
        var winback: WinbackContext? = nil
        /// The garden the hard-paywall trial notices and win-backs name;
        /// `nil` keeps their words without it.
        var growingPlants: GrowingPlants? = nil
        /// For each untaken due day, the fire date of a base reminder already
        /// committed by NotificationManager (persisted, pending, or delivered).
        /// Empty → planner may emit first-time catch-up. Non-empty + fire <= now
        /// → suppress further base for that day. Non-empty + fire > now → re-plan
        /// the same fire date (stable request id across rebuilds).
        let servedBaseFireDateByDueDayEpoch: [Int: Date]
        let calendar: Calendar
        /// The last reminder-time change saved in Settings. Days before it keep
        /// the time they were lived under.
        var reminderChange: ReminderTimeChange? = nil
        /// The rhythm a ledger-backed trial counts with
        /// (`PlusAccessState.schedule`); every calendar day otherwise.
        var trialSchedule: ActiveDaySchedule = .everyCalendarDay
        /// Days that trial counted under earlier pack rhythms
        /// (`PlusAccessState.trialLivedDays`).
        var trialLivedDays: TrialLivedDays? = nil
        /// The trial_length_v1 length (`PlusAccessState.trialLength`).
        var trialLength: TrialLength = .fourteenDays
        /// A grandfathered install's early gift while it governs (ADR 0008):
        /// its required day replaces the long-past trial expiry.
        var earlyGift: EarlyGift? = nil
        /// A paid plan that won't renew or already ended
        /// (`SubscriptionManager.planEnd`). Under hard-paywall terms its
        /// reminders stop there, as they do at a trial's end.
        var planEnd: PlanEnd? = nil

        var clock: ReminderClock {
            ReminderClock(
                current: ReminderTimeChange.Time(hour: reminderHour, minute: reminderMinute),
                change: reminderChange,
                calendar: calendar
            )
        }

        /// The Reverse Trial clock while access rests on the trial alone; nil for
        /// an entitled user or one never granted a trial.
        var trialClock: ReverseTrialClock? {
            guard !hasEntitlement, let trialGrantDate else { return nil }
            return ReverseTrialClock(
                grantDate: trialGrantDate,
                grantZone: trialGrantZone,
                schedule: trialSchedule,
                lived: trialLivedDays,
                fullDays: trialLength.fullDays
            )
        }
    }

    struct DueReminderIntent: Hashable {
        let action: DoseScheduleAction
        let fireDate: Date
        let dueDayEpoch: Int
        let kind: DueReminderKind
        /// Set only on the base reminder for the nearest untaken due day, when
        /// it is a hormone pill, while the streak is in `streakReminderRange`
        /// (ENG-168). Later days stay `nil` because their streak depends on
        /// check-ins that haven't happened yet.
        var streakAtRisk: Int? = nil
    }

    struct SupplyReminderIntent: Hashable {
        let fireDate: Date
        let dueDayEpoch: Int
        let supplyUnitsLeft: Int
        let method: ContraceptiveMethod
    }

    /// The free Cycle Transition Notice (#123): a single informational notice fired at
    /// the user's reminder time on the first break/off-week day, explaining the upcoming
    /// silence and naming the date the active phase resumes. It fills the daily slot a
    /// Due Action Reminder would occupy on active days; on the break day that slot is
    /// otherwise empty.
    struct CycleTransitionIntent: Hashable {
        /// Start-of-day epoch of the first break/off-week day (the transition day).
        let transitionDayEpoch: Int
        let fireDate: Date
        let method: ContraceptiveMethod
        /// Start-of-day of the day the active phase resumes (the next active-phase start).
        let resumeDate: Date
    }

    /// A Reverse Trial notice (#168): a plain informational local notification
    /// on trial day 10, day 13, or day 15 (the expiry-day notice). Not a Smart
    /// Reminder: never gated by Plus, never a re-fire.
    struct TrialExpiryWarningIntent: Hashable {
        /// Trial day the notice belongs to (10, 13, or 15), grant day = day 0.
        let day: Int
        let fireDate: Date
        let cohort: TrialEndPaywallCohort
        let terms: TrialEndAccessTerms
        let plants: GrowingPlants?
    }

    /// The early gift's two notices (ADR 0008). Informational, never
    /// Plus-gated, and none once the gift is claimed.
    struct EarlyGiftNoticeIntent: Hashable {
        enum Kind: String, CaseIterable {
            /// Three days before the last waiting day, 20:00 like the trial warnings.
            case waiting
            /// The first required day, at the reminder time it replaces.
            case required
        }

        let kind: Kind
        let fireDate: Date
    }

    /// The end of a paid plan she set not to renew. Informational, never
    /// Plus-gated, and only under hard-paywall terms.
    struct PlanEndNoticeIntent: Hashable {
        enum Kind: String, CaseIterable {
            /// Two calendar days before the end day, 20:00 like the trial warnings.
            case warning
            /// The end day, at her reminder time once the plan is over.
            case ended
        }

        let kind: Kind
        let fireDate: Date
        let endsAt: Date
        /// The ended note names the lock too once she has chosen apps to block.
        let cohort: TrialEndPaywallCohort
        /// The reminder that stops, which the ended note names.
        let reminder: ReminderTimeChange.Time
    }

    enum Intent: Hashable {
        case due(DueReminderIntent)
        case supply(SupplyReminderIntent)
        case cycleTransition(CycleTransitionIntent)
        case trialExpiryWarning(TrialExpiryWarningIntent)
        case winback(WinbackIntent)
        case earlyGiftNotice(EarlyGiftNoticeIntent)
        case planEndNotice(PlanEndNoticeIntent)

        /// Fire date of a reminder that needs app access; `nil` for the trial,
        /// gift and plan notices and win-backs, which belong to the paywall.
        var reminderFireDate: Date? {
            switch self {
            case .due(let due): due.fireDate
            case .supply(let supply): supply.fireDate
            case .cycleTransition(let notice): notice.fireDate
            case .trialExpiryWarning, .winback, .earlyGiftNotice, .planEndNotice: nil
            }
        }
    }

    func planReminders(_ input: Input) -> [Intent] {
        let intents = planAccessibleReminders(input)
        guard let accessEnd = governingPlanEnd(input)?.endsAt ?? hardPaywallAccessEnd(input) else { return intents }
        return intents.filter { intent in
            guard let fireDate = intent.reminderFireDate else { return true }
            return fireDate < accessEnd
        }
    }

    private func planAccessibleReminders(_ input: Input) -> [Intent] {
        // Smart Reminders gating: free users keep exactly one Due Action Reminder
        // with no auto-retries. Supply reminders are planned
        // separately below and are unaffected. The stored settings are read but not
        // mutated (ADR 0004).
        let effectiveRetryLimit = input.smartRemindersEnabled ? input.autoReminderRetryLimit : 0

        let supplyIntent = planSupplyReminder(input)
        // The Cycle Transition Notice is free and not gated by `smartRemindersEnabled`.
        let cycleTransitionIntent = planCycleTransitionNotice(input)
        // Trial expiry warnings (#168) are informational, never Plus-gated.
        let trialWarningIntents = planTrialExpiryWarnings(input)
        let winbackIntents = planWinbacks(input)
        let giftNoticeIntents = planEarlyGiftNotices(input)
        let planEndIntents = planPlanEndNotices(input)
        let reservedAuxiliarySlots = (supplyIntent == nil ? 0 : 1)
            + (cycleTransitionIntent == nil ? 0 : 1)
            + trialWarningIntents.count
            + winbackIntents.count
            + giftNoticeIntents.count
            + planEndIntents.count
        let dueReminderBudget = max(0, Self.maxPendingReminders - reservedAuxiliarySlots)
        guard dueReminderBudget > 0 else {
            var auxiliary: [Intent] = []
            if let supplyIntent { auxiliary.append(.supply(supplyIntent)) }
            if let cycleTransitionIntent { auxiliary.append(.cycleTransition(cycleTransitionIntent)) }
            auxiliary.append(contentsOf: trialWarningIntents.map(Intent.trialExpiryWarning))
            auxiliary.append(contentsOf: winbackIntents.map(Intent.winback))
            auxiliary.append(contentsOf: giftNoticeIntents.map(Intent.earlyGiftNotice))
            auxiliary.append(contentsOf: planEndIntents.map(Intent.planEndNotice))
            return Array(auxiliary.prefix(Self.maxPendingReminders))
        }

        let packActions = input.candidateDueActions.filter { action in
            Self.daysPastPackEnd(action.date, pack: input.pack, calendar: input.calendar) == nil
        }
        let newPackActions = Self.newPackActions(
            from: input.scheduleDay,
            pack: input.pack,
            nudge: input.newPackNudge,
            calendar: input.calendar
        )
        let dueActions = (packActions + newPackActions).filter { action in
            // Break and passive days are never reminder-bearing, even if a
            // stale or malformed candidate bypasses DoseScheduleEngine's scan.
            guard action.type.requiresUserAction else { return false }
            let key = epochDay(for: action.date, calendar: input.calendar)
            return input.statusByEpochDay[key] != .taken
        }
        let isNewPackDay = { (action: DoseScheduleAction) in
            Self.daysPastPackEnd(action.date, pack: input.pack, calendar: input.calendar) != nil
        }
        let baseDueActions = Array(dueActions.prefix(min(Self.baseReminderCount, dueReminderBudget)))
        let nearestDueDayEpoch = dueActions.first.map { epochDay(for: $0.date, calendar: input.calendar) }

        var dueIntents: [DueReminderIntent] = []
        var retryAnchorByEpoch: [Int: Date] = [:]

        for due in baseDueActions {
            let dueDay = input.calendar.startOfDay(for: due.date)
            let dueEpoch = Int(dueDay.timeIntervalSince1970)
            let served = input.servedBaseFireDateByDueDayEpoch[dueEpoch]
            let anchor = originalFirstReminderDate(
                dueDay: dueDay,
                now: input.now,
                clock: input.clock,
                servedBaseFireDate: served,
                scheduleDay: input.scheduleDay,
                calendar: input.calendar
            )
            let firstReminderDate = firstBaseReminderDateForDueAction(
                dueDay: dueDay,
                now: input.now,
                clock: input.clock,
                servedBaseFireDate: served,
                scheduleDay: input.scheduleDay,
                calendar: input.calendar
            )

            if let firstReminderDate,
               input.clock.isOpen(day: dueDay, now: firstReminderDate) {
                let firstKind: DueReminderKind = isNewPackDay(due) ? .newPack : .base
                let namesStreak = firstKind == .base
                    && due.method == .pill
                    && due.type.enforcesAdherence
                    && dueEpoch == nearestDueDayEpoch
                    && Self.streakReminderRange.contains(input.currentStreak)
                dueIntents.append(
                    DueReminderIntent(
                        action: due,
                        fireDate: firstReminderDate,
                        dueDayEpoch: dueEpoch,
                        kind: firstKind,
                        streakAtRisk: namesStreak ? input.currentStreak : nil
                    )
                )
            }

            retryAnchorByEpoch[dueEpoch] = dueIntents.last(where: { $0.dueDayEpoch == dueEpoch })?.fireDate ?? anchor
        }

        var plannedIntents = dueIntents

        // Plan follow-ups for every untaken due day in the follow-up window up
        // front, since nothing rebuilds when the window rolls over at the next
        // reminder. During a Reverse Trial they stop where its Plus Access ends.
        let trialEnd = trialAccessEnd(input)
        for due in baseDueActions.prefix(Self.followUpDayCount) where !isNewPackDay(due) {
            let remainingBudget = dueReminderBudget - plannedIntents.count
            guard remainingBudget > 0 else { break }
            let retries = planRetryReminders(
                for: due,
                retryAnchorByEpoch: retryAnchorByEpoch,
                now: input.now,
                intervalMinutes: input.autoReminderIntervalMinutes,
                retryLimit: effectiveRetryLimit,
                clock: input.clock,
                budget: remainingBudget,
                calendar: input.calendar
            )
            plannedIntents.append(contentsOf: retries.filter { retry in
                trialEnd.map { retry.fireDate < $0 } ?? true
            })
        }

        var intents = plannedIntents.prefix(dueReminderBudget).map(Intent.due)
        if let supplyIntent {
            intents.append(.supply(supplyIntent))
        }
        if let cycleTransitionIntent {
            intents.append(.cycleTransition(cycleTransitionIntent))
        }
        intents.append(contentsOf: trialWarningIntents.map(Intent.trialExpiryWarning))
        intents.append(contentsOf: winbackIntents.map(Intent.winback))
        intents.append(contentsOf: giftNoticeIntents.map(Intent.earlyGiftNotice))
        intents.append(contentsOf: planEndIntents.map(Intent.planEndNotice))
        return Array(intents.prefix(Self.maxPendingReminders))
    }

    /// When a hard-paywall user's trial ends, Pillie stops reminding them until
    /// they choose a plan. Grandfathered (legacy) users and subscribers keep
    /// their reminders. Only the trial notices may fire past this moment.
    private func hardPaywallAccessEnd(_ input: Input) -> Date? {
        if let giftRequiredAt = earlyGiftAccessEnd(input) { return giftRequiredAt }
        guard input.trialEndTerms == .hardPaywall else { return nil }
        return trialAccessEnd(input)
    }

    /// A grandfathered install's reminders stop when its gift is required,
    /// while its terms still read legacy during the 30 waiting days.
    private func earlyGiftAccessEnd(_ input: Input) -> Date? {
        guard !input.hasEntitlement, let gift = input.earlyGift else { return nil }
        return gift.requiredAt(calendar: input.calendar)
    }

    private func planEarlyGiftNotices(_ input: Input) -> [EarlyGiftNoticeIntent] {
        guard !input.hasEntitlement, let gift = input.earlyGift else { return [] }
        let lastWaitingDay = gift.lastWaitingDay(calendar: input.calendar)
        return EarlyGiftNoticeIntent.Kind.allCases.compactMap { kind in
            let (day, hour, minute): (Date?, Int, Int) = switch kind {
            case .waiting:
                (input.calendar.date(byAdding: .day, value: -3, to: lastWaitingDay), 20, 0)
            case .required:
                (gift.requiredAt(calendar: input.calendar), input.reminderHour, input.reminderMinute)
            }
            guard let day else { return nil }
            let fireDate = reminderDate(on: day, hour: hour, minute: minute, calendar: input.calendar)
            guard fireDate > input.now else { return nil }
            return EarlyGiftNoticeIntent(kind: kind, fireDate: fireDate)
        }
    }

    /// A paid plan that stops, when it outlasts the trial under hard-paywall
    /// terms. A grandfathered install keeps its reminders, and a governing
    /// early gift sets its own end. An install with no trial grant meets no
    /// wall, so its reminders are left alone.
    private func governingPlanEnd(_ input: Input) -> PlanEnd? {
        guard input.trialEndTerms == .hardPaywall, input.earlyGift == nil, input.trialGrantDate != nil,
              PlusEnding(planEnd: input.planEnd, trialExpiry: trialAccessEnd(input)) == .plan
        else { return nil }
        return input.planEnd
    }

    private func planPlanEndNotices(_ input: Input) -> [PlanEndNoticeIntent] {
        guard let planEnd = governingPlanEnd(input) else { return [] }
        return PlanEndNoticeIntent.Kind.allCases.compactMap { kind in
            let fireDate: Date? = switch kind {
            case .warning:
                input.calendar.date(byAdding: .day, value: -2, to: planEnd.endsAt).map {
                    reminderDate(on: $0, hour: 20, minute: 0, calendar: input.calendar)
                }
            case .ended:
                endedNoticeDate(endsAt: planEnd.endsAt, input)
            }
            guard let fireDate, fireDate > input.now else { return nil }
            return PlanEndNoticeIntent(
                kind: kind,
                fireDate: fireDate,
                endsAt: planEnd.endsAt,
                cohort: input.trialCohort,
                reminder: input.clock.current
            )
        }
    }

    /// Her reminder time on the end day once the plan is over; otherwise the
    /// end itself, never before 09:00.
    private func endedNoticeDate(endsAt: Date, _ input: Input) -> Date {
        let reminder = reminderDate(on: endsAt, hour: input.reminderHour, minute: input.reminderMinute, calendar: input.calendar)
        guard reminder < endsAt else { return reminder }
        let morning = reminderDate(on: endsAt, hour: 9, minute: 0, calendar: input.calendar)
        return max(endsAt, morning)
    }

    /// When a Reverse Trial's Plus Access ends; `nil` for an entitled user or
    /// one never granted a trial.
    private func trialAccessEnd(_ input: Input) -> Date? {
        input.trialClock?.expiryMoment(calendar: input.calendar)
    }

    /// Plans the Reverse Trial notices (#168 / ADR 0007) from
    /// `trialNoticeSlots`: the day-10 and day-13 warnings at 20:00, 5 and 2
    /// local days before expiry, so copy ("in 5 days", "tomorrow night") stays
    /// true when an active-day trial's break slides expiry, plus the day-15 notice at 10:00 on the
    /// expiry day itself.
    private func planTrialExpiryWarnings(_ input: Input) -> [TrialExpiryWarningIntent] {
        // Entitled users never see expiry pressure: a mid-trial purchase replans
        // and the pending notices fall out of the managed set as stale.
        guard let expiry = trialAccessEnd(input) else { return [] }
        // Win-back slot 1 says the same thing on the same day (ENG-173).
        let winbackOwnsExpiryDay = input.winback != nil && input.trialEndTerms == .hardPaywall
        return Self.trialNoticeSlots.compactMap { slot in
            if winbackOwnsExpiryDay, slot.calendarDaysBeforeExpiry == 0 { return nil }
            guard let noticeDay = input.calendar.date(
                byAdding: .day,
                value: -slot.calendarDaysBeforeExpiry,
                to: expiry
            ) else {
                return nil
            }
            let fireDate = reminderDate(
                on: noticeDay,
                hour: slot.hour,
                minute: 0,
                calendar: input.calendar
            )
            // A notice whose moment already passed is never scheduled: an aged
            // or expired trial keeps only notices still ahead of it. (A past
            // calendar trigger would otherwise fire immediately.)
            guard fireDate > input.now else { return nil }
            return TrialExpiryWarningIntent(
                day: slot.day,
                fireDate: fireDate,
                cohort: input.trialCohort,
                terms: input.trialEndTerms,
                plants: input.growingPlants
            )
        }
    }

    /// The win-back pushes (ENG-173) only follow a hard-paywall expiry, the
    /// same moment the reminders stop.
    private func planWinbacks(_ input: Input) -> [WinbackIntent] {
        guard let context = input.winback, let expiry = hardPaywallAccessEnd(input) else { return [] }
        return WinbackPlanner.plan(
            WinbackPlanInput(
                now: input.now,
                expiry: expiry,
                reminderHour: input.reminderHour,
                reminderMinute: input.reminderMinute,
                cohort: input.trialCohort,
                plants: input.growingPlants,
                context: context,
                calendar: input.calendar
            )
        )
    }

    private func planRetryReminders(
        for due: DoseScheduleAction,
        retryAnchorByEpoch: [Int: Date],
        now: Date,
        intervalMinutes: Int,
        retryLimit: Int,
        clock: ReminderClock,
        budget: Int,
        calendar: Calendar
    ) -> [DueReminderIntent] {
        let cappedBudget = min(budget, retryLimit)
        guard cappedBudget > 0 else { return [] }

        let dueDay = calendar.startOfDay(for: due.date)
        let dueEpoch = Int(dueDay.timeIntervalSince1970)

        guard let anchor = retryAnchorByEpoch[dueEpoch] else {
            return []
        }

        let windowEnd = clock.deadline(for: dueDay) ?? endOfDayExclusive(for: dueDay, calendar: calendar)
        let interval = TimeInterval(max(1, intervalMinutes) * 60)
        var nextFire = anchor.addingTimeInterval(interval)

        // Repeats caps the follow-ups per dose, so a slot that already passed still counts.
        var slots = 0
        var intents: [DueReminderIntent] = []
        while slots < retryLimit && intents.count < cappedBudget && nextFire < windowEnd {
            slots += 1
            if nextFire > now {
                intents.append(
                    DueReminderIntent(
                        action: due,
                        fireDate: nextFire,
                        dueDayEpoch: dueEpoch,
                        kind: .retry
                    )
                )
            }
            nextFire.addTimeInterval(interval)
        }

        return intents
    }

    private func planSupplyReminder(_ input: Input) -> SupplyReminderIntent? {
        guard input.supplyReminderEnabled, let moment = Self.supplyReminderMoment(
            pack: input.pack,
            scheduleDay: input.scheduleDay,
            refillReminderThresholdDays: input.refillReminderThresholdDays,
            patchRestockReminderThresholdPatches: input.patchRestockReminderThresholdPatches,
            clock: input.clock,
            calendar: input.calendar
        ) else { return nil }

        // One-shot, like the Cycle Transition Notice: once the threshold day's
        // reminder moment passes, a rebuild must not turn it into a catch-up
        // that re-fires after every foreground, check-in, or background refresh.
        guard moment.fireDate > input.now else { return nil }

        let dueDayEpoch = Int(input.calendar.startOfDay(for: moment.triggerDay).timeIntervalSince1970)
        return SupplyReminderIntent(
            fireDate: moment.fireDate,
            dueDayEpoch: dueDayEpoch,
            supplyUnitsLeft: moment.supplyUnitsLeft,
            method: input.pack.method
        )
    }

    struct SupplyReminderMoment: Equatable {
        /// The threshold day on or after the schedule day.
        let triggerDay: Date
        /// The reminder moment on `triggerDay`. It can be in the past on the threshold day itself.
        let fireDate: Date
        let supplyUnitsLeft: Int
        /// The threshold day already passed in this pack, so `triggerDay` is in the next one.
        let isInNextPack: Bool
    }

    /// When the supply reminder lands for a pack. Settings shows this date, so it
    /// has to stay the one the notification uses. Nil for the ring, which has none.
    static func supplyReminderMoment(
        pack: PillPack,
        scheduleDay: Date,
        refillReminderThresholdDays: Int,
        patchRestockReminderThresholdPatches: Int,
        clock: ReminderClock,
        calendar: Calendar
    ) -> SupplyReminderMoment? {
        let today = calendar.startOfDay(for: scheduleDay)
        let cycleLength = max(1, pack.cycleLength)
        let currentDayIndex = pack.cycleDayIndex(on: today, calendar: calendar)

        let supplyUnitsLeft: Int
        let thresholdDayIndex: Int

        switch pack.method {
        case .pill:
            let pillsLeft = min(refillReminderThresholdDays, cycleLength)
            supplyUnitsLeft = pillsLeft
            thresholdDayIndex = max(0, cycleLength - pillsLeft)
        case .patch:
            let patchesLeft = patchRestockReminderThresholdPatches
            supplyUnitsLeft = patchesLeft
            thresholdDayIndex = patchesLeft == 2 ? 0 : 7 // cycle day 1 or 8
        case .ring:
            return nil
        }

        let deltaToThresholdDay = (thresholdDayIndex - currentDayIndex + cycleLength) % cycleLength

        guard let triggerDay = calendar.date(byAdding: .day, value: deltaToThresholdDay, to: today) else {
            return nil
        }

        return SupplyReminderMoment(
            triggerDay: triggerDay,
            fireDate: clock.reminder(on: triggerDay) ?? triggerDay,
            supplyUnitsLeft: supplyUnitsLeft,
            isInNextPack: thresholdDayIndex < currentDayIndex
        )
    }

    /// Plans the free Cycle Transition Notice (#123) for the next break/off week.
    ///
    /// Scans forward from today for the first active→break boundary (a silent break day
    /// while the previous day is not), which lands on the first pill-free day for a
    /// no-pill pack and the first off-week day after removal for the patch/ring. A
    /// sugar-pill break keeps its daily reminder, so it gets no notice. The
    /// notice fires at the user's reminder time on that day and never coincides with an
    /// active-phase / new-pack start (those are active days, already covered by a Due
    /// Action Reminder). Continuous regimens with no break week (e.g. 28/0, 365/0) get
    /// no notice.
    private func planCycleTransitionNotice(_ input: Input) -> CycleTransitionIntent? {
        guard input.cycleTransitionEnabled else { return nil }
        guard input.pack.breakDays > 0 else { return nil }

        let calendar = input.calendar
        let cycleLength = max(1, input.pack.cycleLength)
        let today = calendar.startOfDay(for: input.scheduleDay)

        // Look up to ~two cycles ahead so the boundary is always reachable regardless of
        // where in the cycle "today" falls.
        let scanLimit = cycleLength * 2 + 2

        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return nil }
        var previousIsBreak = isSilentBreakDay(yesterday, pack: input.pack, calendar: calendar)

        var cursor = today
        var transitionDay: Date?
        for _ in 0..<scanLimit {
            // Past the pack's end the schedule wraps into a cycle nobody started.
            guard Self.daysPastPackEnd(cursor, pack: input.pack, calendar: calendar) == nil else { break }
            let currentIsBreak = isSilentBreakDay(cursor, pack: input.pack, calendar: calendar)
            if currentIsBreak && !previousIsBreak {
                transitionDay = cursor
                break
            }
            previousIsBreak = currentIsBreak
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }

        guard let transitionDay else { return nil }

        let fireDate = input.clock.reminder(on: transitionDay) ?? transitionDay
        // This is a one-shot informational notice, not a due action. Once its scheduled
        // moment passes, a later app-driven rebuild must not turn it into a catch-up
        // reminder and re-fire it throughout the transition day.
        guard fireDate > input.now,
              fireDate < endOfDayExclusive(for: transitionDay, calendar: calendar) else {
            return nil
        }

        guard let resumeDate = firstActiveDay(
            after: transitionDay,
            pack: input.pack,
            calendar: calendar,
            withinDays: cycleLength + 1
        ) else {
            return nil
        }

        return CycleTransitionIntent(
            transitionDayEpoch: Int(transitionDay.timeIntervalSince1970),
            fireDate: fireDate,
            method: input.pack.method,
            resumeDate: resumeDate
        )
    }

    /// A break day with nothing due. A sugar-pill day keeps its Due Action
    /// Reminder, so a sugar break has no silence to explain.
    private func isSilentBreakDay(_ date: Date, pack: PillPack, calendar: Calendar) -> Bool {
        guard let action = DoseScheduleEngine.dueAction(on: date, pack: pack, calendar: calendar) else { return false }
        return action.isBreak && !action.type.requiresUserAction
    }

    /// First non-break (active-phase) day strictly after `day`, i.e. the day the active
    /// phase resumes. Scans at most `withinDays` days forward.
    private func firstActiveDay(after day: Date, pack: PillPack, calendar: Calendar, withinDays: Int) -> Date? {
        var cursor = day
        for _ in 0..<max(0, withinDays) {
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { return nil }
            cursor = next
            if !isSilentBreakDay(cursor, pack: pack, calendar: calendar) {
                return cursor
            }
        }
        return nil
    }

    private func firstBaseReminderDateForDueAction(
        dueDay: Date,
        now: Date,
        clock: ReminderClock,
        servedBaseFireDate: Date?,
        scheduleDay: Date,
        calendar: Calendar
    ) -> Date? {
        let configured = clock.reminder(on: dueDay) ?? dueDay
        let windowEnd = clock.deadline(for: dueDay) ?? endOfDayExclusive(for: dueDay, calendar: calendar)

        guard isCatchUpTerritory(
            dueDay: dueDay,
            now: now,
            configuredFireDate: configured,
            scheduleDay: scheduleDay,
            calendar: calendar
        ) else {
            return configured
        }

        let catchUp = now.addingTimeInterval(TimeInterval(Self.catchupDelayMinutes * 60))
        // A catch-up is planned at most a minute out, so a served base later than
        // that is still pending at an older, later reminder time. That time no
        // longer applies, so the day catches up instead.
        if let served = servedBaseFireDate, served <= catchUp {
            if served <= now { return nil }
            if served < windowEnd { return served }
            return nil
        }

        return catchUp
    }

    /// The day's original first-reminder moment, anchoring retry cadence. Outside
    /// catch-up territory this is the configured time.
    private func originalFirstReminderDate(
        dueDay: Date,
        now: Date,
        clock: ReminderClock,
        servedBaseFireDate: Date?,
        scheduleDay: Date,
        calendar: Calendar
    ) -> Date {
        let configured = clock.reminder(on: dueDay) ?? dueDay
        if let servedBaseFireDate,
           isCatchUpTerritory(
            dueDay: dueDay,
            now: now,
            configuredFireDate: configured,
            scheduleDay: scheduleDay,
            calendar: calendar
           ) {
            return servedBaseFireDate
        }
        return configured
    }

    /// Catch-up territory is the live dose day after that day's reminder has passed.
    private func isCatchUpTerritory(
        dueDay: Date,
        now: Date,
        configuredFireDate: Date,
        scheduleDay: Date,
        calendar: Calendar
    ) -> Bool {
        calendar.isDate(dueDay, inSameDayAs: scheduleDay) && configuredFireDate <= now
    }

    private func reminderDate(on day: Date, hour: Int, minute: Int, calendar: Calendar) -> Date {
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components) ?? day
    }

    private func endOfDayExclusive(for day: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(24 * 60 * 60)
    }

    private func epochDay(for date: Date, calendar: Calendar) -> Int {
        Int(calendar.startOfDay(for: date).timeIntervalSince1970)
    }
}

extension ReminderSoundSlot {
    init(_ kind: ReminderSchedulePlanner.DueReminderKind) {
        switch kind {
        case .base, .newPack: self = .first
        case .retry: self = .followUp
        }
    }
}
