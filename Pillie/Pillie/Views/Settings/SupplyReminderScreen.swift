//
//  SupplyReminderScreen.swift
//  Pillie
//

import SwiftUI

/// Settings > Supply reminder, a sheet (Paper, A2 · Settings sub-screens): a switch,
/// one stepper, and a line that turns the setting into the real date the
/// reminder arrives. Under it, the reminder to start a new pack: a switch, how
/// often and for how long. Each change saves and reschedules at once.
struct SupplyReminderScreen: View {
    let store: PillStore

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    private let settingsFeedback = SettingsInteractionFeedback()

    private var isPatch: Bool { store.pack.method == .patch }

    private var options: [Int] {
        isPatch ? PillStore.patchRestockReminderThresholdOptions : PillStore.refillReminderThresholdOptions
    }

    private var threshold: Int {
        isPatch ? store.patchRestockReminderThresholdPatches : store.refillReminderThresholdDays
    }

    var body: some View {
        let enabled = store.supplyReminderEnabled
        SettingsEditorSheet(title: string("settings.supply_reminder.title")) {
            SettingsCard(cornerRadius: 24) {
                SettingsToggleRow(
                    glyph: nil,
                    title: string("settings.supply_reminder.toggle"),
                    isOn: Binding(
                        get: { store.supplyReminderEnabled },
                        set: { isOn in
                            withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
                                ScheduleCriticalSettingChange.saveSettingsSupplyReminderEnabled(store: store, enabled: isOn)
                            }
                        }
                    )
                )
                .accessibilityIdentifier("supplyReminderToggle")
                if enabled {
                    SettingsRowDivider()
                    thresholdStepper
                        .transition(.opacity)
                }
            }
            if enabled, let dateLine {
                Text(dateLine)
                    .font(.pillie(14))
                    .foregroundStyle(PillieTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                    .contentTransition(.opacity)
                    .transition(.opacity)
                    .accessibilityIdentifier("supplyReminderDate")
            }
            if enabled {
                Text(string("settings.supply_reminder.once"))
                    .font(.pillie(14))
                    .foregroundStyle(PillieTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                    .transition(.opacity)
                    .accessibilityIdentifier("supplyReminderOnce")
            }
            newPackCard
                .padding(.top, 12)
        }
    }

    private var newPackCard: some View {
        let nudge = store.newPackNudge
        return SettingsCard(cornerRadius: 24) {
            SettingsToggleRow(
                glyph: nil,
                title: string("settings.new_pack_reminder.toggle"),
                isOn: Binding(
                    get: { store.newPackNudge.isEnabled },
                    set: { isOn in saveNewPackNudge { $0.isEnabled = isOn } }
                )
            )
            .accessibilityIdentifier("newPackReminderToggle")
            if nudge.isEnabled {
                SettingsRowDivider()
                newPackStepper(
                    titleKey: "settings.new_pack_reminder.every",
                    current: nudge.everyDays,
                    options: ReminderSchedulePlanner.NewPackNudge.everyDaysOptions,
                    identifier: "newPackReminderEvery"
                ) { nudge, days in nudge.everyDays = days }
                    .transition(.opacity)
                SettingsRowDivider()
                newPackStepper(
                    titleKey: "settings.new_pack_reminder.for",
                    current: nudge.forDays,
                    options: ReminderSchedulePlanner.NewPackNudge.forDaysOptions,
                    identifier: "newPackReminderFor"
                ) { nudge, days in nudge.forDays = days }
                    .transition(.opacity)
            }
        }
    }

    private func newPackStepper(
        titleKey: String,
        current: Int,
        options: [Int],
        identifier: String,
        set: @escaping (inout ReminderSchedulePlanner.NewPackNudge, Int) -> Void
    ) -> some View {
        SettingsStepperRow(
            glyph: nil,
            title: string(titleKey),
            value: daysText(current),
            lower: SettingsStepper.neighbor(of: current, in: options, up: false).map(daysText),
            higher: SettingsStepper.neighbor(of: current, in: options, up: true).map(daysText),
            identifier: identifier
        ) { up in
            guard let next = SettingsStepper.neighbor(of: current, in: options, up: up) else { return }
            settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
            saveNewPackNudge { set(&$0, next) }
        }
    }

    private func saveNewPackNudge(_ change: (inout ReminderSchedulePlanner.NewPackNudge) -> Void) {
        var nudge = store.newPackNudge
        change(&nudge)
        withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
            ScheduleCriticalSettingChange.saveSettingsNewPackNudge(store: store, nudge: nudge)
        }
    }

    private func daysText(_ days: Int) -> String {
        PillieLocalization.formatted("home.countdown.days", locale: locale, arguments: Int64(days))
    }

    private var thresholdStepper: some View {
        let current = threshold
        return SettingsStepperRow(
            glyph: nil,
            title: string("settings.supply_reminder.before_end"),
            value: valueText(current),
            lower: SettingsStepper.neighbor(of: current, in: options, up: false).map(valueText),
            higher: SettingsStepper.neighbor(of: current, in: options, up: true).map(valueText),
            identifier: "supplyReminderThreshold"
        ) { up in
            guard let next = SettingsStepper.neighbor(of: current, in: options, up: up) else { return }
            settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
            withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
                ScheduleCriticalSettingChange.saveSettingsSupplyReminderThreshold(store: store, threshold: next)
            }
        }
    }

    private var dateLine: String? {
        let date = SupplyReminderDate.next(
            moment: ReminderSchedulePlanner.supplyReminderMoment(
                pack: store.pack,
                scheduleDay: store.today,
                refillReminderThresholdDays: store.refillReminderThresholdDays,
                patchRestockReminderThresholdPatches: store.patchRestockReminderThresholdPatches,
                clock: store.reminderClock,
                calendar: .current
            ),
            cycleLength: store.pack.cycleLength,
            now: PillieClock.now,
            clock: store.reminderClock,
            calendar: .current
        )
        return date.map { SupplyReminderDate.line(for: $0, locale: locale) }
    }

    private func valueText(_ value: Int) -> String {
        PillieLocalization.formatted(
            isPatch ? "settings.supply_reminder.patches_left" : "home.countdown.days",
            locale: locale,
            arguments: Int64(value)
        )
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}

/// The next time the supply reminder arrives, as the line under the stepper reads it.
struct SupplyReminderDate: Equatable {
    let fireDate: Date
    let isInNextPack: Bool

    /// Today's reminder moment already passed on the threshold day, so the next
    /// one is the same day of the next pack.
    static func next(
        moment: ReminderSchedulePlanner.SupplyReminderMoment?,
        cycleLength: Int,
        now: Date,
        clock: ReminderClock,
        calendar: Calendar
    ) -> SupplyReminderDate? {
        guard let moment else { return nil }
        if moment.fireDate > now {
            return SupplyReminderDate(fireDate: moment.fireDate, isInNextPack: moment.isInNextPack)
        }
        guard let nextDay = calendar.date(byAdding: .day, value: max(1, cycleLength), to: moment.triggerDay) else {
            return nil
        }
        return SupplyReminderDate(fireDate: clock.reminder(on: nextDay) ?? nextDay, isInNextPack: true)
    }

    static func line(for date: SupplyReminderDate, locale: Locale) -> String {
        let formatted = date.fireDate.formatted(
            Date.FormatStyle(locale: locale).weekday(.wide).month(.wide).day()
        )
        return PillieLocalization.formatted(
            date.isInNextPack ? "settings.supply_reminder.date.next_pack" : "settings.supply_reminder.date.this_pack",
            locale: locale,
            arguments: formatted
        )
    }
}
