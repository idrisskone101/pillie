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
    @State private var appeared = false
    @State private var hasAnimatedIn = false
    /// Pushed sub-screens. See `SettingsDestination.presentation`.
    @State private var path: [SettingsDestination] = []
    @State private var sheet: SettingsDestination?
    @State private var showPaywall = false
    @State private var showManageSubscription = false
    @State private var showOpenLineMailFallback = false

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
        .openLineMailFallbackAlert(isPresented: $showOpenLineMailFallback)
    }

    private var root: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text(PillieLocalization.string("settings.navigation.title", locale: locale))
                    .font(.pillieExtraBold(42))
                    .tracking(-0.84)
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
                moreSection
                    .modifier(FadeInUp(appeared: appeared, delay: 0.25))
                #if DEBUG
                developerSection
                    .modifier(FadeInUp(appeared: appeared, delay: 0.25))
                #endif
            }
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .padding(.top, 68)
            // Clears the floating tab capsule (95 pt) with the board's 28 pt margin.
            .padding(.bottom, 123)
        }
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
                    value: hasPlus ? .none : .plus,
                    trailing: 16
                ) {
                    open(hasPlus ? .reminderMessages : .upsell(.reminderMessages))
                }
                SettingsRowDivider()
                if hasPlus {
                    intervalStepper
                    SettingsRowDivider()
                    retryStepper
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

    private var intervalStepper: some View {
        let options = PillStore.autoReminderIntervalOptions
        let current = store.autoReminderIntervalMinutes
        return SettingsStepperRow(
            glyph: .bell,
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
        let options = PillStore.autoReminderRetryLimitOptions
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
                SettingsNavigationRow(glyph: methodGlyph, title: string("settings.method.title"), value: .text(protocolSummary)) {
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
                SettingsRowDivider()
                SettingsToggleRow(
                    glyph: .pauseCircle,
                    tone: .lavender,
                    title: string("settings.break_notice.title"),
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
                } else if blocking.hasAppsSelected {
                    PausedAppsSummaryRow(
                        state: blocking.selectionState,
                        tiles: PausedAppTile.tiles(for: blocking.activitySelection, count: blocking.selectionState.selectedCount),
                        isOn: blocking.isEffectivelyOn,
                        action: openBlockedApps
                    )
                    .accessibilityIdentifier("settingsAppBlockingRow")
                } else {
                    SettingsNavigationRow(
                        glyph: .grid,
                        title: string("settings.section.blocking"),
                        value: .text(string("empty.blocked_apps.title")),
                        action: openBlockedApps
                    )
                    .accessibilityIdentifier("settingsAppBlockingRow")
                }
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
                SettingsRowDivider()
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
        }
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
        case .cycleDay:
            CycleDayEditor(store: store)
                .presentationDetents([dynamicTypeSize.isAccessibilitySize ? .large : .height(400)])
                .presentationDragIndicator(.hidden)
                .presentationBackground(PillieTheme.bg)
        case .supplyReminder:
            RefillReminderThresholdEditor(store: store)
                .presentationDetents([.height(410)])
                .presentationDragIndicator(.hidden)
                .presentationBackground(PillieTheme.bg)
        case .appBlocking:
            BlockedAppsEditor(surface: .settings)
        case .language:
            LanguagePickerSheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationBackground(PillieTheme.bg)
        case .upsell(let upsell):
            upsellSheet(upsell)
                .presentationDetents([.height(PlusUpsellSheet.compactPresentationHeight)])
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
        count == 0
            ? string("global.status.off")
            : PillieLocalization.formatted("plus_setup.reminders.repeats_chip", locale: locale, arguments: Int64(count))
    }

    private var methodGlyph: PillieIcon.Glyph {
        switch store.pack.method {
        case .pill: .pill
        case .patch: .patch
        case .ring: .ring
        }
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

// MARK: - Refill Reminder Threshold Editor

private struct RefillReminderThresholdEditor: View {
    @Bindable var store: PillStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.locale) private var locale

    @State private var selectedThreshold: Int = 5

    private let settingsFeedback = SettingsInteractionFeedback()

    private var isPatchMethod: Bool {
        store.pack.method == .patch
    }

    private var editorTitle: String {
        SettingsPresentation.supplyReminderTitle(
            method: store.pack.method,
            locale: locale
        )
    }

    private var thresholdOptions: [Int] {
        isPatchMethod ? PillStore.patchRestockReminderThresholdOptions : PillStore.refillReminderThresholdOptions
    }

    var body: some View {
        SettingsSheetContainer(title: editorTitle, bottomPadding: 0) {
            VStack(spacing: 16) {
                ForEach(thresholdOptions, id: \.self) { option in
                    Button {
                        selectedThreshold = option
                    } label: {
                        HStack {
                            Text(thresholdLabel(for: option))
                                .font(.pillieBodyBold())
                                .foregroundStyle(PillieTheme.textPrimary)
                            Spacer()
                            Image(systemName: selectedThreshold == option ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selectedThreshold == option ? PillieTheme.coral : PillieTheme.textMuted)
                        }
                        .padding(14)
                        .background(PillieTheme.cardWhite)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(PillieTheme.sageHalf, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)

            Button {
                settingsFeedback.commitScheduleSave(accessibilityReduceMotion: accessibilityReduceMotion)
                ScheduleCriticalSettingChange.saveSettingsSupplyReminderThreshold(
                    store: store,
                    threshold: selectedThreshold
                )
                dismiss()
            } label: {
                Text(PillieLocalization.string("global.action.save", locale: locale))
            }
            .buttonStyle(.pillieDark)
            .padding(.horizontal, 28)
        }
        .onAppear {
            selectedThreshold = isPatchMethod
                ? store.patchRestockReminderThresholdPatches
                : store.refillReminderThresholdDays
        }
    }

    private func thresholdLabel(for option: Int) -> String {
        option.formatted(.number.locale(locale))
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
