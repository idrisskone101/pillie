//
//  SettingsView.swift
//  Pillie
//

import SwiftUI
import StoreKit
import FamilyControls

struct SettingsView: View {
    @Environment(PillStore.self) var store
    @Environment(AppLanguagePreference.self) private var languagePreference
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.openURL) private var openURL
    @Environment(\.openMissedDosePage) private var openMissedDosePage
    /// Where the missed dose page grows from: the HELP row.
    @State private var missedDoseRowSpot = ScreenSpot()
    /// Nil while the garden switch is off.
    @Environment(GardenStore.self) private var gardenStore: GardenStore?
    @State private var appeared = false
    @State private var hasAnimatedIn = false
    /// Pushed sub-screens. See `SettingsDestination.presentation`.
    @State private var path: [SettingsDestination] = []
    @State private var sheet: SettingsDestination?
    @State private var showPaywall = false
    @State private var showManageSubscription = false
    @State private var showOpenLineMailFallback = false
    @State private var whatsNew: WhatsNewPresentation?
    /// The repeat count a switched-off follow-up comes back with.
    @State private var repeatsBeforeOff: Int?

    private let settingsFeedback = SettingsInteractionFeedback()

    var body: some View {
        NavigationStack(path: $path) {
            root
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: SettingsDestination.self) { destination($0) }
        }
        .sheet(item: $sheet) { destination($0) }
        .fullScreenCover(isPresented: $showPaywall) {
            HonestPaywallHost(
                entry: .settingsSubscription,
                surface: .settingsSubscription,
                onDismiss: { showPaywall = false }
            )
        }
        .manageSubscriptionsSheet(isPresented: $showManageSubscription)
        .whatsNewPanel($whatsNew)
        .openLineMailFallbackAlert(isPresented: $showOpenLineMailFallback)
        .onReceive(NotificationCenter.default.publisher(for: .pillieIncomingSoundFile)) { _ in
            openIncomingSound()
        }
        .onAppear(perform: openIncomingSound)
        .onReceive(NotificationCenter.default.publisher(for: .pillieSettingsPendingDestination)) { _ in
            openPendingDestination()
        }
        .onAppear(perform: openPendingDestination)
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: .pillieDebugOpenSoundDraft)) { _ in
            path = []
            sheet = .reminderSound
        }
        #endif
    }

    private var root: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text(PillieLocalization.string("settings.navigation.title", locale: locale))
                    .font(.pillieExtraBold(42))
                    .pillieTracking(-0.84)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 10)
                    .modifier(FadeInUp(appeared: appeared, delay: 0))

                reminderSection
                    .modifier(FadeInUp(appeared: appeared, delay: 0.05))
                messagesSection
                    .modifier(FadeInUp(appeared: appeared, delay: 0.1))
                routineSection
                    .modifier(FadeInUp(appeared: appeared, delay: 0.15))
                blockingSection
                    .modifier(FadeInUp(appeared: appeared, delay: 0.2))
                gardenSection
                    .modifier(FadeInUp(appeared: appeared, delay: 0.25))
                moreSection
                    .modifier(FadeInUp(appeared: appeared, delay: 0.25))
                if MissedDoseSwitch.isOn {
                    helpSection
                        .modifier(FadeInUp(appeared: appeared, delay: 0.25))
                }
                #if DEBUG
                developerSection
                    .modifier(FadeInUp(appeared: appeared, delay: 0.25))
                #endif
            }
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .padding(.top, PillieTheme.tabRootTopPadding)
            // Clears the floating tab capsule (95 pt) with the board's 28 pt margin.
            .padding(.bottom, 123)
        }
        .modifier(TabRootStatusBarFade())
        .background(PillieTheme.bg.ignoresSafeArea())
        .onAppear {
            guard !hasAnimatedIn else { return }
            hasAnimatedIn = true
            withAnimation(PillieTheme.fadeInUpCurve) {
                appeared = true
            }
        }
    }

    // MARK: - Sections

    private var reminderSection: some View {
        section("settings.section.reminder", first: true) {
            ReminderTimeCard(minutes: store.reminderHour * 60 + store.reminderMinute) { minutes in
                guard minutes != store.reminderHour * 60 + store.reminderMinute else { return }
                ScheduleCriticalSettingChange.saveSettingsReminderTime(
                    store: store,
                    hour: minutes / 60,
                    minute: minutes % 60
                )
            }
        }
    }

    private var messagesSection: some View {
        section("settings.section.messages_followups") {
            SettingsCard {
                let hasPlus = SubscriptionManager.shared.hasPlusAccess
                SettingsNavigationRow(
                    glyph: .chat,
                    title: string("settings.custom_messages.title"),
                    value: hasPlus ? .text(reminderMessagesSummary) : .plus,
                    trailing: 16
                ) {
                    open(hasPlus ? .reminderMessages : .upsell(.reminderMessages))
                }
                SettingsRowDivider()
                SettingsNavigationRow(
                    glyph: .music,
                    title: string("settings.reminder_sound.title"),
                    value: hasPlus ? .text(ReminderSoundNames.firstReminder(store.reminderSound, locale: locale)) : .plus,
                    trailing: 16
                ) {
                    open(hasPlus ? .reminderSound : .upsell(.reminderSound))
                }
                .accessibilityIdentifier("settingsReminderSoundRow")
                SettingsRowDivider()
                if hasPlus {
                    followUpToggle
                    if store.autoReminderRetryLimit > 0 {
                        SettingsRowDivider()
                        intervalStepper
                            .transition(.opacity)
                        SettingsRowDivider()
                        retryStepper
                            .transition(.opacity)
                    }
                } else {
                    SettingsNavigationRow(glyph: .bell, title: string("settings.followup.every"), value: .plus, trailing: 16) {
                        open(.upsell(.followUps))
                    }
                    SettingsRowDivider()
                    SettingsNavigationRow(glyph: .alarm, title: string("settings.followup.repeat_up_to"), value: .plus, trailing: 16) {
                        open(.upsell(.followUps))
                    }
                }
            }
        }
    }

    private var followUpToggle: some View {
        SettingsToggleRow(
            glyph: .bell,
            title: string("settings.followup.title"),
            detail: string("settings.followup.body"),
            isOn: Binding(
                get: { store.autoReminderRetryLimit > 0 },
                set: { isOn in
                    let current = store.autoReminderRetryLimit
                    guard isOn != (current > 0) else { return }
                    if !isOn { repeatsBeforeOff = current }
                    let next = isOn ? (repeatsBeforeOff ?? store.followUpDefaults.retryLimit) : 0
                    withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
                        ScheduleCriticalSettingChange.saveSettingsAutoReminderRetryLimit(store: store, retryLimit: next)
                    }
                }
            )
        )
        .accessibilityIdentifier("settingsFollowUpToggle")
    }

    private var intervalStepper: some View {
        let options = PillStore.autoReminderIntervalOptions
        let current = store.autoReminderIntervalMinutes
        return SettingsStepperRow(
            glyph: .clock,
            title: string("settings.followup.every"),
            value: intervalText(current),
            lower: SettingsStepper.neighbor(of: current, in: options, up: false).map(intervalText),
            higher: SettingsStepper.neighbor(of: current, in: options, up: true).map(intervalText),
            identifier: "settingsFollowUpInterval"
        ) { up in
            guard let next = SettingsStepper.neighbor(of: current, in: options, up: up) else { return }
            settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
            ScheduleCriticalSettingChange.saveSettingsAutoReminderInterval(store: store, intervalMinutes: next)
        }
    }

    private var retryStepper: some View {
        // The switch above is the one way to turn follow-ups off.
        let options = PillStore.autoReminderRetryLimitOptions.filter { $0 > 0 }
        let current = store.autoReminderRetryLimit
        return SettingsStepperRow(
            glyph: .alarm,
            title: string("settings.followup.repeat_up_to"),
            value: retryText(current),
            lower: SettingsStepper.neighbor(of: current, in: options, up: false).map(retryText),
            higher: SettingsStepper.neighbor(of: current, in: options, up: true).map(retryText),
            identifier: "settingsFollowUpRepeats"
        ) { up in
            guard let next = SettingsStepper.neighbor(of: current, in: options, up: up) else { return }
            settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
            ScheduleCriticalSettingChange.saveSettingsAutoReminderRetryLimit(store: store, retryLimit: next)
        }
    }

    private var routineSection: some View {
        section("settings.section.cycle") {
            SettingsCard {
                SettingsNavigationRow(glyph: store.pack.method.icon, title: string("settings.method.title"), value: .text(protocolSummary)) {
                    open(.method)
                    ProductAnalyticsTelemetry.live.protocolSettingsOpened()
                }
                SettingsRowDivider()
                SettingsNavigationRow(
                    glyph: .calendar,
                    title: string("settings.cycle_day.title"),
                    value: .text(PillieLocalization.formatted(
                        "settings.cycle_day.value",
                        locale: locale,
                        arguments: Int64(store.currentDayIndex + 1)
                    ))
                ) {
                    open(.cycleDay)
                    ProductAnalyticsTelemetry.live.cycleDaySettingsOpened()
                }
                .accessibilityIdentifier("settingsCycleDayRow")
                SettingsRowDivider()
                SettingsToggleRow(
                    glyph: .pauseCircle,
                    tone: .lavender,
                    title: string("settings.break_notice.title"),
                    detail: string("settings.break_notice.body"),
                    isOn: Binding(
                        get: { store.cycleTransitionNoticeEnabled },
                        set: { ScheduleCriticalSettingChange.saveCycleTransitionNoticeEnabled(store: store, enabled: $0) }
                    )
                )
                .accessibilityIdentifier("settingsBreakNoticeToggle")
                if store.pack.method != .ring {
                    SettingsRowDivider()
                    SettingsNavigationRow(
                        glyph: .refresh,
                        tone: .ink,
                        title: string("settings.supply_reminder.title"),
                        value: .text(supplyReminderValue)
                    ) {
                        open(.supplyReminder)
                        ProductAnalyticsTelemetry.live.supplyReminderSettingsOpened()
                    }
                    .accessibilityIdentifier("settingsSupplyReminderRow")
                }
            }
        }
    }

    private var blockingSection: some View {
        section("settings.section.blocking") {
            SettingsCard {
                let blocking = AppBlockingManager.shared
                if !SubscriptionManager.shared.hasPlusAccess {
                    SettingsNavigationRow(glyph: .grid, title: string("settings.section.blocking"), value: .plus) {
                        openSensitive(.upsell(.appBlocking))
                    }
                } else {
                    SettingsNavigationRow(
                        glyph: .grid,
                        title: string("settings.section.blocking"),
                        value: .text(blockingRowValue(blocking)),
                        action: openBlockedApps
                    )
                    .accessibilityIdentifier("settingsAppBlockingRow")
                }
            }
        }
    }

    /// Shown with the garden switch on, locked or not, so the tab can be hidden without Plus.
    @ViewBuilder
    private var gardenSection: some View {
        if let gardenStore {
            let garden = gardenStore.garden
            section("garden.navigation.title") {
                SettingsCard {
                    // A frozen garden waters nothing, so the choice waits until it wakes.
                    if !garden.isFrozen {
                        SettingsToggleRow(
                            glyph: .pill,
                            tone: .sage,
                            title: string("settings.garden.waters_itself.title"),
                            detail: string("settings.garden.waters_itself.body"),
                            isOn: Binding(
                                get: { gardenStore.garden.watersItself },
                                set: { gardenStore.setWatersItself($0) }
                            )
                        )
                        .accessibilityIdentifier("settingsGardenWatersItselfToggle")
                        .transition(.opacity)
                        SettingsRowDivider()
                    }
                    SettingsToggleRow(
                        glyph: .pottedPlant,
                        tone: .sage,
                        title: string("settings.garden.show.title"),
                        detail: string("settings.garden.show.body"),
                        isOn: Binding(
                            get: { !gardenStore.garden.isHidden },
                            set: { gardenStore.setHidden(!$0, from: store) }
                        )
                    )
                    .accessibilityIdentifier("settingsGardenShowToggle")
                }
                .animation(
                    PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion),
                    value: garden.isFrozen
                )
            }
        }
    }

    private var moreSection: some View {
        section("settings.section.more") {
            SettingsCard {
                SettingsNavigationRow(glyph: .sparkle, title: string("settings.subscription.title"), value: .text(subscriptionRowValue)) {
                    let response = settingsFeedback.sensitiveOrDestructiveChange(accessibilityReduceMotion: accessibilityReduceMotion)
                    withAnimation(response.motionProfile.animation) {
                        if SubscriptionManager.shared.hasEntitlement {
                            showManageSubscription = true
                        } else {
                            showPaywall = true
                        }
                    }
                    ProductAnalyticsTelemetry.live.subscriptionSettingsOpened()
                }
                SettingsRowDivider()
                SettingsNavigationRow(glyph: .globe, title: string("settings.language.title"), value: .text(languageRowValue)) {
                    open(.language)
                }
                .accessibilityIdentifier("settingsLanguageRow")
                if let release = WhatsNewCatalog.latest(atOrBelow: WhatsNewSeenVersion.current()) {
                    SettingsRowDivider()
                    SettingsNavigationRow(glyph: .star, title: string("settings.whats_new.title")) {
                        let response = settingsFeedback.openRow(accessibilityReduceMotion: accessibilityReduceMotion)
                        withAnimation(response.motionProfile.animation) {
                            whatsNew = WhatsNewPresentation(release: release, source: .settings)
                        }
                    }
                    .accessibilityIdentifier("settingsWhatsNewRow")
                }
                SettingsRowDivider()
                SettingsNavigationRow(glyph: .heart, title: string("global.action.rate_pillie")) {
                    ProductAnalyticsTelemetry.live.ratePillieTapped(source: .settings)
                    openURL(PillieAppStore.writeReviewURL)
                }
                .accessibilityIdentifier("settingsRatePillieRow")
                if !MissedDoseSwitch.isOn {
                    SettingsRowDivider()
                    contactRows
                }
            }
        }
    }

    /// Board 3F: with the missed dose notice on, the contact rows move under HELP beside
    /// "Missed or late dose?". With it off, Settings reads as it always has.
    private var helpSection: some View {
        section("settings.section.help") {
            SettingsCard {
                let entry = missedDoseEntryPoint
                SettingsNavigationRow(
                    glyph: .info,
                    title: string("missed_dose.settings.title"),
                    subtitle: entry.subtitle
                ) {
                    openMissedDosePage(entry.pageLabel, from: MissedDosePageOrigin(
                        spot: missedDoseRowSpot, cornerRadius: PillieTheme.cardRadius, fill: PillieTheme.cardWhite
                    ))
                }
                .modifier(ReportsSpot(spot: missedDoseRowSpot))
                .accessibilityIdentifier("settingsMissedDoseRow")
                SettingsRowDivider()
                contactRows
            }
        }
    }

    @ViewBuilder
    private var contactRows: some View {
        SettingsNavigationRow(glyph: .bulb, title: string("settings.support.suggestion")) {
            openMailOrFallback(OpenLine.mailURL(for: .suggestion, locale: locale))
            ProductAnalyticsTelemetry.live.openLineSuggestionTapped()
        }
        SettingsRowDivider()
        SettingsNavigationRow(glyph: .flag, title: string("settings.support.issue_report")) {
            // Diagnostics are gathered live here and injected as plain
            // values; `OpenLine` composes a deterministic body that
            // carries device/app info only, never routine data.
            openMailOrFallback(OpenLine.mailURL(for: .issueReport(.current()), locale: locale))
            ProductAnalyticsTelemetry.live.openLineIssueReportTapped()
        }
    }

    /// Board 3F: the row opens the page for the method in use, and its sub-line names the
    /// country only where a source there has a page.
    private var missedDoseEntryPoint: MissedDoseEntryPoint {
        let method = store.pack.method
        let country = MissedDoseCountry.current
        return MissedDoseEntryPoint(
            method: method,
            sources: MissedDoseLinkTable.shipped.sources(
                country: country,
                task: MissedDoseEntryPoint.pageLabel(for: method).task,
                language: locale.language.languageCode?.identifier
            ),
            country: country,
            locale: locale
        )
    }

    #if DEBUG
    private var developerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingsSectionHeader(title: "Developer")
                .padding(.top, 14)
            SettingsCard {
                SettingsNavigationRow(glyph: .sliders, tone: .ink, title: "Jump to a QA state", value: .text("Simulator only")) {
                    sheet = .developerMenu
                }
                .accessibilityIdentifier("settingsDeveloperMenuRow")
            }
        }
    }
    #endif

    private func section<Content: View>(
        _ titleKey: String,
        first: Bool = false,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingsSectionHeader(title: string(titleKey))
                .padding(.top, first ? 0 : 14)
            content()
        }
    }

    // MARK: - Destinations

    @ViewBuilder
    private func destination(_ destination: SettingsDestination) -> some View {
        switch destination {
        case .method:
            ProtocolEditor(store: store)
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
        case .reminderMessages:
            CustomReminderMessagesEditor(store: store)
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationBackground(PillieTheme.bg)
        case .reminderSound:
            ReminderSoundSheet(store: store)
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationBackground(PillieTheme.bg)
        case .cycleDay:
            if store.pack.method == .pill {
                CycleDaySheet(store: store)
            } else {
                // The board draws the pill only; the patch and ring keep the day stepper.
                CycleDayEditor(store: store)
                    .presentationDetents([dynamicTypeSize.isAccessibilitySize ? .large : .height(400)])
                    .presentationDragIndicator(.hidden)
                    .presentationBackground(PillieTheme.bg)
            }
        case .supplyReminder:
            SupplyReminderScreen(store: store)
        case .appBlocking:
            BlockedAppsEditor(surface: .settings)
        case .language:
            LanguageScreen()
        case .upsell(let upsell):
            upsellSheet(upsell)
                .presentationDetents([
                    dynamicTypeSize.isAccessibilitySize ? .large : .height(PlusUpsellSheet.compactPresentationHeight),
                ])
                .presentationDragIndicator(.hidden)
                .presentationBackground(PillieTheme.bg)
        #if DEBUG
        case .developerMenu:
            DeveloperMenuView()
        #endif
        }
    }

    @ViewBuilder
    private func upsellSheet(_ upsell: SettingsDestination.PlusUpsell) -> some View {
        switch upsell {
        case .reminderMessages:
            PlusUpsellSheet.customReminders()
        case .reminderSound:
            PlusUpsellSheet.reminderSound()
        case .followUps:
            PlusUpsellSheet.smartReminders()
        case .appBlocking:
            PlusUpsellSheet.appBlocking(action: store.dueAction(on: store.today), method: store.pack.method)
        }
    }

    private func open(_ destination: SettingsDestination) {
        let response = settingsFeedback.openRow(accessibilityReduceMotion: accessibilityReduceMotion)
        withAnimation(response.motionProfile.animation) { show(destination) }
    }

    /// A sound file opened in Pillie. The sheet takes the file itself, so a
    /// sheet that is already open picks it up too.
    private func openIncomingSound() {
        switch IncomingSoundFile.pending {
        case .file:
            path = []
            sheet = .reminderSound
        case .upsell:
            guard IncomingSoundFile.takeUpsell() else { return }
            path = []
            sheet = .upsell(.reminderSound)
        case nil:
            return
        }
    }

    /// Where What's New (or another outside request) asked Settings to open, the way
    /// `settingsMissedDoseRow` or `settingsReminderSoundRow` would open it themselves.
    private func openPendingDestination() {
        switch SettingsPendingDestination.take() {
        case .reminderSound:
            path = []
            sheet = .reminderSound
        case .missedDose:
            // Switched off in Debug: land on Settings with nothing open, same as a tap on a
            // page that doesn't exist would.
            guard MissedDoseSwitch.isOn else { return }
            openMissedDosePage(missedDoseEntryPoint.pageLabel, from: MissedDosePageOrigin(
                spot: missedDoseRowSpot, cornerRadius: PillieTheme.cardRadius, fill: PillieTheme.cardWhite
            ))
        case .manageSubscription:
            // Once the plan is over the wall takes her instead.
            guard SubscriptionManager.shared.hasEntitlement else { return }
            path = []
            showManageSubscription = true
        case nil:
            return
        }
    }

    private func openSensitive(_ destination: SettingsDestination) {
        let response = settingsFeedback.sensitiveOrDestructiveChange(accessibilityReduceMotion: accessibilityReduceMotion)
        withAnimation(response.motionProfile.animation) { show(destination) }
    }

    private func show(_ destination: SettingsDestination) {
        switch destination.presentation {
        case .sheet: sheet = destination
        case .push: path.append(destination)
        }
    }

    private func openBlockedApps() {
        openSensitive(.appBlocking)
        ProductAnalyticsTelemetry.live.blockedAppsSettingsOpened(
            hasSelection: AppBlockingManager.shared.hasAppsSelected
        )
    }

    private func openMailOrFallback(_ mailURL: URL?) {
        openURL.openLineMail(mailURL) {
            showOpenLineMailFallback = true
        }
    }

    // MARK: - Values

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }

    private func intervalText(_ minutes: Int) -> String {
        PillieLocalization.formatted("plus_setup.reminders.interval_chip", locale: locale, arguments: Int64(minutes))
    }

    private func retryText(_ count: Int) -> String {
        PillieLocalization.formatted("plus_setup.reminders.repeats_chip", locale: locale, arguments: Int64(count))
    }

    private var reminderMessagesSummary: String {
        let hasCustom = [
            store.customDueReminderTitle,
            store.customDueReminderBody,
            store.customRetryReminderTitle,
            store.customRetryReminderBody,
        ].contains { CustomReminderCopy.isCustomized($0) }
        return SettingsPresentation.reminderMessagesSummary(hasCustom: hasCustom, locale: locale)
    }

    private func blockingRowValue(_ blocking: AppBlockingManager) -> String {
        guard blocking.hasAppsSelected else { return string("empty.blocked_apps.title") }
        return blocking.isEffectivelyOn
            ? PausedAppsWording.count(blocking.selectionState, locale: locale)
            : string("global.status.off")
    }

    private var protocolSummary: String {
        let method = store.pack.method.localizedTitle(locale: locale)
        guard store.pack.method == .pill else { return method }
        return PillieLocalization.formatted(
            "settings.method.summary",
            locale: locale,
            arguments: method,
            Int64(store.pack.activeDays),
            Int64(store.pack.breakDays)
        )
    }

    private var languageRowValue: String {
        switch languagePreference.selection {
        case .system:
            return string("settings.language.system")
        default:
            return languagePreference.selection.nativeName
        }
    }

    /// `hasEntitlement` is false during a Reverse Trial (only `hasPlusAccess`
    /// includes it), so a trial shows its countdown instead of "Free".
    private var subscriptionRowValue: String {
        let manager = SubscriptionManager.shared
        if manager.hasEntitlement { return string("global.status.on") }
        if manager.hasPlusAccess {
            let trial = TrialStatusPresentation.make(
                state: manager.plusAccessState,
                calendar: .current,
                now: Date(),
                locale: locale,
                hardPaywallEnabled: manager.hardPaywallEnabled,
                termsCohort: manager.trialTermsCohort
            )
            return trial?.countdownLabel
                ?? PillieLocalization.string("trial.status.active_short", table: "Commerce", locale: locale)
        }
        return string("global.status.free")
    }

    private var supplyReminderValue: String {
        guard store.supplyReminderEnabled else { return string("global.status.off") }
        switch store.pack.method {
        case .patch:
            return PillieLocalization.formatted(
                "settings.supply_reminder.patches_left",
                locale: locale,
                arguments: Int64(store.patchRestockReminderThresholdPatches)
            )
        case .pill, .ring:
            return PillieLocalization.formatted(
                "settings.supply_reminder.days_before",
                locale: locale,
                arguments: Int64(store.refillReminderThresholdDays)
            )
        }
    }
}

// MARK: - Cycle Day Editor

private struct CycleDayEditor: View {
    @Bindable var store: PillStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.locale) private var locale

    @State private var selectedCycleDay: Int = 1

    private let settingsFeedback = SettingsInteractionFeedback()

    private var cycleLength: Int {
        max(1, store.pack.cycleLength)
    }

    var body: some View {
        SettingsSheetContainer(
            title: PillieLocalization.string("settings.cycle_day.title", locale: locale),
            bottomPadding: 0
        ) {
            Text(SettingsPresentation.cycleDay(
                day: selectedCycleDay,
                total: cycleLength,
                locale: locale
            ))
                .font(.pillieHeadline())
                .foregroundStyle(PillieTheme.textPrimary)

            Stepper(
                value: $selectedCycleDay,
                in: 1...cycleLength
            ) {
                Text(PillieLocalization.string("settings.cycle_day.adjust", locale: locale))
                    .font(.pillieBody())
                    .foregroundStyle(PillieTheme.textMuted)
            }
            .padding(.horizontal, 20)

            Text(PillieLocalization.string("settings.cycle_day.history_note", locale: locale))
                .font(.pillieCaption())
                .foregroundStyle(PillieTheme.textMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)

            Button {
                settingsFeedback.commitScheduleSave(accessibilityReduceMotion: accessibilityReduceMotion)
                store.updateCycleDay(selectedCycleDay)
                ProductAnalyticsTelemetry.live.cycleDaySaved()
                StreakChangeReport.record(store, reason: .packChange)
                dismiss()
            } label: {
                Text(PillieLocalization.string("global.action.save", locale: locale))
            }
            .buttonStyle(.pillieDark)
            .padding(.horizontal, 28)
        }
        .onAppear {
            selectedCycleDay = store.currentDayIndex + 1
        }
    }
}

#Preview {
    SettingsView()
        .environment(PillStore.previewStore())
        .environment(AppLanguagePreference())
}
