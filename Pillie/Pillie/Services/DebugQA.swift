#if DEBUG
import Foundation

enum DebugQA {
    static func apply(_ scenario: DebugQAScenario, store: PillStore) {
        switch scenario {
        case .missedRecentDays:
            completeOnboarding()
            store.replacePack(with: .missedRecentDays())
        case .packComplete:
            completeOnboarding()
            store.replacePack(with: .completedTwentyOneSevenPack())
        case .marketingCalendar:
            completeOnboarding()
            store.replacePack(with: .marketingScreenshot())
        case .trialActive:
            applyTrial(
                store: store,
                daysAgo: 2,
                cohort: .postCutover,
                hardPaywallEnabled: true,
                blockerConfigured: true,
                subscriber: false
            )
        case .trialEveOfBreak:
            applyTrialEveOfBreak(store: store)
        case .trialMidBreak:
            applyTrialDuringBreak(store: store)
        case .trialLastDay:
            applyTrial(
                store: store,
                daysAgo: SubscriptionManager.shared.trialLength.fullDays,
                cohort: .postCutover,
                hardPaywallEnabled: true,
                blockerConfigured: true,
                subscriber: false
            )
        case .trialExpiredNewUserBlocker:
            applyExpiredPaywall(
                store: store,
                cohort: .postCutover,
                hardPaywallEnabled: true,
                blockerConfigured: true,
                success: false
            )
        case .trialExpiredNewUserReminder:
            applyExpiredPaywall(
                store: store,
                cohort: .postCutover,
                hardPaywallEnabled: true,
                blockerConfigured: false,
                success: false
            )
        case .trialExpiredNewUserSuccess:
            applyExpiredPaywall(
                store: store,
                cohort: .postCutover,
                hardPaywallEnabled: true,
                blockerConfigured: true,
                success: true
            )
        case .trialExpiredNewUserRollback:
            applyExpiredPaywall(
                store: store,
                cohort: .postCutover,
                hardPaywallEnabled: false,
                blockerConfigured: true,
                success: false
            )
        // Legacy terms after the trial now exist only with the kill switch off:
        // with it on, a pre-cutover install starts its sunset (ADR 0008).
        case .trialExpiredGrandfatherBlocker:
            applyExpiredPaywall(
                store: store,
                cohort: .preCutover,
                hardPaywallEnabled: false,
                blockerConfigured: true,
                success: false
            )
        case .trialExpiredGrandfatherReminder:
            applyExpiredPaywall(
                store: store,
                cohort: .preCutover,
                hardPaywallEnabled: false,
                blockerConfigured: false,
                success: false
            )
        case .trialExpiredNewUserReturning:
            applyExpiredPaywall(
                store: store,
                cohort: .postCutover,
                hardPaywallEnabled: true,
                blockerConfigured: false,
                success: false,
                pack: .freshReinstall()
            )
        case .trialExpiredGrandfatherReturning:
            applyExpiredPaywall(
                store: store,
                cohort: .preCutover,
                hardPaywallEnabled: false,
                blockerConfigured: false,
                success: false,
                pack: .freshReinstall()
            )
        case .plusSubscriber:
            completeOnboarding()
            persistInstallCohort(.postCutover)
            SubscriptionManager.shared.debugSetHardPaywallEnabled(nil)
            SubscriptionManager.shared.setPlusForTesting(true)
            SubscriptionManager.shared.debugOverrideTrialGrantDate(nil)
            AppBlockingManager.shared.debugBlockerConfiguredOverride = nil
        case .existingUserTrialAnnouncement:
            completeOnboarding()
            persistInstallCohort(.preCutover)
            SubscriptionManager.shared.setPlusForTesting(false)
            SubscriptionManager.shared.debugOverrideTrialGrantDate(nil)
            UserDefaults.standard.removeObject(forKey: ExistingUserTrialGrant.handledStorageKey)
            AppBlockingManager.shared.debugBlockerConfiguredOverride = nil
        case .reviewAsk:
            ReviewAskDebug.arm()  // with nothing asked yet
            seedReviewAskStreak(2, plus: false, store: store)
        case .clearTrial:
            UserDefaults.standard.removeObject(forKey: TrialExpiredEvent.firedStorageKey)
            UserDefaults.standard.removeObject(forKey: TrialExpiryWarningDelivery.sentDaysStorageKey)
            UserDefaults.standard.removeObject(forKey: TrialEndPaywallAutoPresentation.shownStorageKey)
            UserDefaults.standard.removeObject(forKey: HonestPaywallScreen.debugSuccessStateKey)
            UserDefaults.standard.removeObject(forKey: EarlyGiftContent.offerShownStorageKey)
            SubscriptionManager.shared.debugOverrideTrialGrantDate(nil)
            SubscriptionManager.shared.debugSetHardPaywallEnabled(nil)
            SubscriptionManager.shared.debugSetEarlyGift(start: nil, code: nil)
        }

        reconcile(store: store)
        NotificationCenter.default.post(name: .pillieDebugQADidApply, object: scenario)
    }

    /// `pillie://debug/routine-day?method=patch|ring&day=N`: an onboarded Plus user on cycle day N.
    /// History board states (ENG-260). Pair with `/fixed-now`: `board` and
    /// `midpack` and `dayone` are drawn on November 17, 2026, `afterbreak` on November 29.
    static func applyHistoryState(_ state: String, store: PillStore) {
        completeOnboarding()
        func pack(days: Int, missed: Set<Int> = [], firstLiveDaysAgo: Int? = nil) -> DebugPackHistoryPlan {
            let regimen = PackRegimen(activeDays: 21, breakDays: 7)
            let statuses: [PillDay.Status] = (0..<days).map { index in
                if regimen.day(atIndex: index % regimen.totalDays).kind != .active { return .breakDay }
                return missed.contains(index) ? .missed : .taken
            }
            return DebugPackHistoryPlan(startDaysAgo: days, pastStatuses: statuses, firstLiveDaysAgo: firstLiveDaysAgo)
        }
        store.setStreakResetDateForTesting(nil)
        switch state {
        case "midpack":
            store.replacePacks(with: [pack(days: 8, firstLiveDaysAgo: 0)])
            // As onboarding on pill 9 does: the backfilled pills don't count toward the streak.
            store.setStreakResetDateForTesting(Calendar.current.startOfDay(for: PillieClock.now))
        case "afterbreak":
            store.replacePacks(with: [pack(days: 28, missed: [3, 9]), pack(days: 0)])
        case "dayone":
            store.replacePacks(with: [pack(days: 0, firstLiveDaysAgo: 0)])
        default:
            store.replacePacks(with: [pack(days: 16, missed: [3, 9])])
        }
    }

    /// `pillie://debug/review-ask?streak=N`: an onboarded pill user with `days` taken before today
    /// and today due, so one check-in on Home makes a streak of `days + 1`.
    static func applyReviewAsk(streak days: Int, plus: Bool, store: PillStore) {
        seedReviewAskStreak(days, plus: plus, store: store)
        reconcile(store: store)
        NotificationCenter.default.post(name: .pillieDebugQADidApply, object: nil)
    }

    private static func seedReviewAskStreak(_ days: Int, plus: Bool, store: PillStore) {
        completeOnboarding(selectedFreePlan: !plus)
        SubscriptionManager.shared.setPlusForTesting(plus)
        store.replacePacks(with: [
            DebugPackHistoryPlan(startDaysAgo: days, pastStatuses: Array(repeating: .taken, count: days)),
        ])
        store.setStreakResetDateForTesting(nil)
    }

    static func applyRoutineDay(_ method: ContraceptiveMethod, cycleDay: Int, store: PillStore) {
        completeOnboarding()
        SubscriptionManager.shared.setPlusForTesting(true)
        store.seedRoutineDay(method: method, cycleDay: cycleDay)
        reconcile(store: store)
        NotificationCenter.default.post(name: .pillieDebugQADidApply, object: nil)
    }

    /// The code the debug link offers, since the Test Store offering has none.
    static let earlyGiftFixtureCode = "PILLIEGIFT"

    /// `pillie://debug/early-gift?day=0|10|27|30|31&code=1|0&claimed=1|0&grant=1|0`:
    /// an onboarded, non-paying pre-cutover install on that day of its gift
    /// (31 is the wall). `code=0` is missing metadata: no gift starts.
    /// `claimed=1` turns Plus on a moment later, as a redeemed code would,
    /// since offer codes cannot be redeemed on the simulator. `grant=0` drops
    /// the old trial grant, the lapsed-entitlement edge case.
    static func applyEarlyGift(day: Int, hasCode: Bool, claims: Bool, keepsTrialGrant: Bool, store: PillStore) {
        completeOnboarding()
        persistInstallCohort(.preCutover)
        store.replacePack(with: .marketingScreenshot())
        resetTrialPresentationFlags()
        UserDefaults.standard.set(true, forKey: ExistingUserTrialGrant.handledStorageKey)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: PillieClock.now)
        let manager = SubscriptionManager.shared
        manager.setPlusForTesting(false)
        manager.debugSetHardPaywallEnabled(true)
        manager.debugOverrideTrialGrantDate(
            keepsTrialGrant ? calendar.date(byAdding: .day, value: -60, to: today) : nil,
            termsCohort: .preCutover
        )
        manager.updateActiveDaySchedule(pack: store.activePack)
        manager.debugSetEarlyGift(
            start: hasCode ? calendar.date(byAdding: .day, value: -day, to: PillieClock.now) : nil,
            code: hasCode ? earlyGiftFixtureCode : ""
        )
        reconcile(store: store)
        NotificationCenter.default.post(name: .pillieDebugQADidApply, object: nil)
        guard claims else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(8))
            manager.setPlusForTesting(true)
        }
    }

    static func applyPillPack(_ regimen: PackRegimen, cycleDay: Int, store: PillStore) {
        applyPillPack(regimen, startingOn: store.anchorDay(for: nil), cycleDay: cycleDay, store: store)
    }

    /// A pack that started on a past day. `cycleDay` cannot reach a pack whose last day has
    /// gone by, which is where the new pack question lives (ENG-320).
    static func applyPillPack(_ regimen: PackRegimen, startingOn startDay: Date, store: PillStore) {
        applyPillPack(regimen, startingOn: startDay, cycleDay: 1, store: store)
    }

    private static func applyPillPack(
        _ regimen: PackRegimen,
        startingOn startDay: Date,
        cycleDay: Int,
        store: PillStore
    ) {
        completeOnboarding()
        SubscriptionManager.shared.setPlusForTesting(true)
        let choice = PackChoice(regimen)
        store.resetAndStartFresh(
            method: .pill,
            regimen: choice.preset,
            customRegimen: choice.preset == .custom ? choice.regimen : nil,
            cycleDay: 1,
            anchorDay: startDay
        )
        if cycleDay > 1 { store.updateCycleDay(cycleDay) }
        reconcile(store: store)
        NotificationCenter.default.post(name: .pillieDebugQADidApply, object: nil)
    }

    private static func completeOnboarding(selectedFreePlan: Bool = false) {
        UserDefaults.standard.set(
            OnboardingFlow.Step.complete.rawValue,
            forKey: OnboardingFlow.stepStorageKey
        )
        UserDefaults.standard.set(
            selectedFreePlan,
            forKey: OnboardingFlow.selectedFreePlanStorageKey
        )
    }

    private static func resetTrialPresentationFlags() {
        UserDefaults.standard.removeObject(forKey: TrialExpiredEvent.firedStorageKey)
        UserDefaults.standard.removeObject(forKey: TrialExpiryWarningDelivery.sentDaysStorageKey)
        UserDefaults.standard.removeObject(forKey: TrialEndPaywallAutoPresentation.shownStorageKey)
        UserDefaults.standard.removeObject(forKey: TrialEndPaywallAutoPresentation.rollbackShownStorageKey)
        UserDefaults.standard.removeObject(forKey: HonestPaywallScreen.debugSuccessStateKey)
        UserDefaults.standard.removeObject(forKey: EarlyGiftContent.offerShownStorageKey)
        SubscriptionManager.shared.debugSetEarlyGift(start: nil, code: nil)
    }

    private static func persistInstallCohort(_ cohort: TrialTermsCohort) {
        UserDefaults.standard.set(
            cohort.rawValue,
            forKey: TrialInstallCohort.assignmentStorageKey
        )
    }

    private static func seedInterventionStats(blockerConfigured: Bool) {
        guard let defaults = AppGroupConstants.sharedDefaults else { return }
        defaults.set(0, forKey: AppGroupKeys.interventionUnflushedCount)
        defaults.set(
            blockerConfigured ? 7 : 0,
            forKey: AppGroupKeys.interventionLifetimeTotal
        )
        defaults.synchronize()
    }

    /// Grant today on pack day 21. Tomorrow is the first placebo day.
    private static func applyTrialEveOfBreak(store: PillStore) {
        completeOnboarding()
        persistInstallCohort(.postCutover)
        store.replacePack(with: .freshReinstall())
        store.updateCycleDay(21)
        resetTrialPresentationFlags()
        seedInterventionStats(blockerConfigured: true)
        SubscriptionManager.shared.setPlusForTesting(false)
        SubscriptionManager.shared.debugSetHardPaywallEnabled(true)
        SubscriptionManager.shared.updateActiveDaySchedule(pack: store.activePack)
        SubscriptionManager.shared.debugOverrideTrialGrantDate(Date(), termsCohort: .postCutover)
        AppBlockingManager.shared.debugBlockerConfiguredOverride = true
        AppBlockingManager.shared.blockingEnabled = true
    }

    /// Grant on the last hormone-active day, land on the last break day.
    /// An active-day trial freezes at 14; a calendar-day trial reads 8.
    private static func applyTrialDuringBreak(store: PillStore) {
        completeOnboarding()
        persistInstallCohort(.postCutover)
        store.replacePack(with: .freshReinstall())
        store.updateCycleDay(28)
        resetTrialPresentationFlags()
        seedInterventionStats(blockerConfigured: true)
        SubscriptionManager.shared.setPlusForTesting(false)
        SubscriptionManager.shared.debugSetHardPaywallEnabled(true)
        let calendar = Calendar.current
        let grant = calendar.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        SubscriptionManager.shared.updateActiveDaySchedule(pack: store.activePack)
        SubscriptionManager.shared.debugOverrideTrialGrantDate(grant, termsCohort: .postCutover)
        AppBlockingManager.shared.debugBlockerConfiguredOverride = true
        AppBlockingManager.shared.blockingEnabled = true
    }

    private static func applyTrial(
        store: PillStore,
        daysAgo: Int,
        cohort: TrialTermsCohort,
        hardPaywallEnabled: Bool,
        blockerConfigured: Bool,
        subscriber: Bool
    ) {
        completeOnboarding()
        persistInstallCohort(cohort)
        store.replacePack(with: .marketingScreenshot())
        resetTrialPresentationFlags()
        seedInterventionStats(blockerConfigured: blockerConfigured)
        SubscriptionManager.shared.setPlusForTesting(subscriber)
        SubscriptionManager.shared.debugSetHardPaywallEnabled(hardPaywallEnabled)
        let schedule = SubscriptionManager.shared.trialDayRule == .activeDays
            ? ActiveDaySchedule(pack: store.activePack)
            : .everyCalendarDay
        SubscriptionManager.shared.updateActiveDaySchedule(schedule)
        let calendar = Calendar.current
        let now = Date()
        let grant: Date
        let fullDays = SubscriptionManager.shared.trialLength.fullDays
        if daysAgo == fullDays,
           let placed = ReverseTrialClock.grantDatePlacingLastCountedDay(
               now: now,
               calendar: calendar,
               schedule: schedule,
               fullDays: fullDays
           ) {
            grant = placed
        } else {
            grant = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
        }
        SubscriptionManager.shared.debugOverrideTrialGrantDate(grant, termsCohort: cohort)
        AppBlockingManager.shared.debugBlockerConfiguredOverride = blockerConfigured
        AppBlockingManager.shared.blockingEnabled = blockerConfigured
    }

    private static func applyExpiredPaywall(
        store: PillStore,
        cohort: TrialTermsCohort,
        hardPaywallEnabled: Bool,
        blockerConfigured: Bool,
        success: Bool,
        pack: DebugPackHistoryPlan = .marketingScreenshot()
    ) {
        completeOnboarding()
        persistInstallCohort(cohort)
        store.replacePack(with: pack)
        resetTrialPresentationFlags()
        seedInterventionStats(blockerConfigured: !pack.pastStatuses.isEmpty && blockerConfigured)
        SubscriptionManager.shared.updateActiveDaySchedule(pack: store.activePack)
        SubscriptionManager.shared.setPlusForTesting(false)
        SubscriptionManager.shared.debugSetHardPaywallEnabled(hardPaywallEnabled)
        SubscriptionManager.shared.debugApplyTrialEndPaywallScenario(
            .expired(termsCohort: cohort)
        )
        AppBlockingManager.shared.debugBlockerConfiguredOverride = blockerConfigured
        AppBlockingManager.shared.blockingEnabled = blockerConfigured
        if success {
            UserDefaults.standard.set(true, forKey: HonestPaywallScreen.debugSuccessStateKey)
        }
    }

    private static func reconcile(store: PillStore) {
        AppBlockingManager.shared.updateAuthorizationStatus()
        store.reconcileBlocking()
    }
}

/// Simulator-only QA catalog. Never compiled into release.
enum DebugQASection: String, CaseIterable, Identifiable {
    case pack
    case trialNewUser
    case trialGrandfather
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pack: return "Pack & calendar"
        case .trialNewUser: return "Trial — new users"
        case .trialGrandfather: return "Trial — grandfathered"
        case .other: return "Other"
        }
    }
}

enum DebugQAScenario: String, CaseIterable, Identifiable {
    case missedRecentDays
    case packComplete
    case marketingCalendar
    case trialActive
    case trialEveOfBreak
    case trialMidBreak
    case trialLastDay
    case trialExpiredNewUserBlocker
    case trialExpiredNewUserReminder
    case trialExpiredNewUserSuccess
    case trialExpiredNewUserRollback
    case trialExpiredGrandfatherBlocker
    case trialExpiredGrandfatherReminder
    case trialExpiredNewUserReturning
    case trialExpiredGrandfatherReturning
    case plusSubscriber
    case existingUserTrialAnnouncement
    case reviewAsk
    case clearTrial

    var id: String { rawValue }

    var section: DebugQASection {
        switch self {
        case .missedRecentDays, .packComplete, .marketingCalendar:
            return .pack
        case .trialActive, .trialEveOfBreak, .trialMidBreak, .trialLastDay, .trialExpiredNewUserBlocker,
             .trialExpiredNewUserReminder, .trialExpiredNewUserSuccess,
             .trialExpiredNewUserRollback, .trialExpiredNewUserReturning:
            return .trialNewUser
        case .trialExpiredGrandfatherBlocker, .trialExpiredGrandfatherReminder,
             .trialExpiredGrandfatherReturning:
            return .trialGrandfather
        case .plusSubscriber, .existingUserTrialAnnouncement, .reviewAsk, .clearTrial:
            return .other
        }
    }

    var title: String {
        switch self {
        case .missedRecentDays: return "Missed the last 2 days"
        case .packComplete: return "Pack finished — start a new pack"
        case .marketingCalendar: return "Marketing calendar (mixed usage)"
        case .trialActive: return "Active Reverse Trial (day 3)"
        case .trialEveOfBreak: return "Trial the day before break week"
        case .trialMidBreak: return "Trial during break week"
        case .trialLastDay: return "Last day of trial"
        case .trialExpiredNewUserBlocker: return "Expired hard paywall (blocker)"
        case .trialExpiredNewUserReminder: return "Expired hard paywall (reminders)"
        case .trialExpiredNewUserSuccess: return "Expired hard paywall — purchased"
        case .trialExpiredNewUserRollback: return "Expired legacy rollback (kill switch off)"
        case .trialExpiredGrandfatherBlocker: return "Expired dismissible paywall (blocker)"
        case .trialExpiredGrandfatherReminder: return "Expired dismissible paywall (reminders)"
        case .trialExpiredNewUserReturning: return "Expired hard paywall (returning)"
        case .trialExpiredGrandfatherReturning: return "Expired dismissible paywall (returning)"
        case .plusSubscriber: return "Plus subscriber home"
        case .existingUserTrialAnnouncement: return "Existing-user trial announcement"
        case .reviewAsk: return "Review ask, one check-in away"
        case .clearTrial: return "Clear trial grant"
        }
    }

    var detail: String {
        switch self {
        case .missedRecentDays:
            return "10-day pack history, last two due days missed."
        case .packComplete:
            return "21/7 pack fully elapsed so Home shows Start New Pack."
        case .marketingCalendar:
            return "Realistic taken/missed mix for screenshots."
        case .trialActive:
            return "Onboarded new-user cohort, 12 days left."
        case .trialEveOfBreak:
            return "Granted today on pack day 21. Break starts tomorrow. Badge is 14 days."
        case .trialMidBreak:
            return "Granted on last active day. Today is a break day. Active-day rule: badge stays at 14. Calendar rule: 8."
        case .trialLastDay:
            return "Onboarded new-user cohort, expires tonight."
        case .trialExpiredNewUserBlocker:
            return "Post-cutover hard wall, loss-framed blocker stats."
        case .trialExpiredNewUserReminder:
            return "Post-cutover hard wall, reminder-only offer."
        case .trialExpiredNewUserSuccess:
            return "Hard wall success state after a sandbox purchase."
        case .trialExpiredNewUserRollback:
            return "Post-cutover install with hard paywall remotely disabled."
        case .trialExpiredGrandfatherBlocker:
            return "Pre-cutover terms, dismissible loss-framed sheet."
        case .trialExpiredGrandfatherReminder:
            return "Pre-cutover terms, dismissible reminder-only sheet."
        case .trialExpiredNewUserReturning:
            return "Post-cutover hard wall after reinstall, no leftover trial stats."
        case .trialExpiredGrandfatherReturning:
            return "Pre-cutover dismissible offer after reinstall, no leftover trial stats."
        case .plusSubscriber:
            return "Paid Plus, onboarding complete."
        case .existingUserTrialAnnouncement:
            return "Onboarded free user, no grant — relaunch to announce."
        case .reviewAsk:
            return "Free pill user, 2 days taken. Check in on Home and Apple's review sheet asks."
        case .clearTrial:
            return "Remove Keychain grant and expiry flags."
        }
    }

    static func scenarios(in section: DebugQASection) -> [DebugQAScenario] {
        allCases.filter { $0.section == section }
    }
}

/// Pure description of a DEBUG pack seed. Index 0 is the pack start date;
/// `pastStatuses.count` equals `startDaysAgo`.
struct DebugPackHistoryPlan: Equatable {
    let startDaysAgo: Int
    let pastStatuses: [PillDay.Status]
    var firstLiveDaysAgo: Int?

    static func missedRecentDays(historyDays: Int = 10, missedCount: Int = 2) -> DebugPackHistoryPlan {
        let count = max(missedCount, historyDays)
        var statuses = Array(repeating: PillDay.Status.taken, count: count)
        let miss = min(missedCount, count)
        if miss > 0 {
            for index in (count - miss)..<count {
                statuses[index] = .missed
            }
        }
        return DebugPackHistoryPlan(startDaysAgo: count, pastStatuses: statuses)
    }

    static func completedTwentyOneSevenPack() -> DebugPackHistoryPlan {
        let regimen = PackRegimen(activeDays: 21, breakDays: 7)
        let statuses: [PillDay.Status] = (0..<regimen.totalDays).map { index in
            regimen.day(atIndex: index).kind == .active ? .taken : .breakDay
        }
        return DebugPackHistoryPlan(startDaysAgo: regimen.totalDays, pastStatuses: statuses)
    }

    static func marketingScreenshot() -> DebugPackHistoryPlan {
        // 18 days of a 21/7 pack: mostly taken, a couple of isolated misses,
        // and one two-day slip so History looks lived-in rather than perfect.
        let pattern: [PillDay.Status] = [
            .taken, .taken, .taken, .missed, .taken,
            .taken, .taken, .taken, .taken, .missed, .missed,
            .taken, .taken, .taken, .missed, .taken,
            .taken, .taken
        ]
        return DebugPackHistoryPlan(startDaysAgo: pattern.count, pastStatuses: pattern)
    }

    /// A pack that starts today with no past days, so an expired grant has no
    /// leftover dose or streak record. Matches a delete-and-reinstall.
    static func freshReinstall() -> DebugPackHistoryPlan {
        DebugPackHistoryPlan(startDaysAgo: 0, pastStatuses: [])
    }
}

extension Notification.Name {
    static let pillieDebugQADidApply = Notification.Name("pillieDebugQADidApply")
    static let pillieDebugPresentHonestPaywall = Notification.Name("pillieDebugPresentHonestPaywall")
}
#endif
