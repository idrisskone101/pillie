//
//  SupplyReminderScreen.swift
//  Pillie
//

import SwiftUI

/// Settings > Supply reminder, a sheet (Paper, A2 · Settings sub-screens). Two
/// cards, each a switch, one stepper and one line under it: the restock
/// reminder with the real date it arrives, then the reminder to start a new
/// pack. Each change saves and reschedules at once.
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
                caption(dateLine + " " + string("settings.supply_reminder.once"))
                    .accessibilityIdentifier("supplyReminderDate")
                    .contentTransition(.opacity)
            }
            newPackCard
                .padding(.top, 12)
            if store.newPackNudge.isEnabled {
                caption(string("settings.new_pack_reminder.until_started"))
                    .accessibilityIdentifier("newPackReminderUntilStarted")
            }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.pillie(14))
            .foregroundStyle(PillieTheme.textMuted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
            .transition(.opacity)
    }

    private var newPackCard: some View {
        SettingsCard(cornerRadius: 24) {
            SettingsToggleRow(
                glyph: nil,
                title: string("settings.new_pack_reminder.toggle"),
                isOn: Binding(
                    get: { store.newPackNudge.isEnabled },
                    set: { isOn in saveNewPackNudge { $0.isEnabled = isOn } }
                )
            )
            .accessibilityIdentifier("newPackReminderToggle")
            if store.newPackNudge.isEnabled {
                SettingsRowDivider()
                cadenceStepper
                    .transition(.opacity)
            }
        }
    }

    private var cadenceStepper: some View {
        let options = ReminderSchedulePlanner.NewPackNudge.Cadence.allCases
        let index = options.firstIndex(of: store.newPackNudge.cadence) ?? 0
        let neighbor = { (up: Bool) in options.indices.contains(index + (up ? 1 : -1)) ? options[index + (up ? 1 : -1)] : nil }
        return SettingsStepperRow(
            glyph: nil,
            title: string("settings.new_pack_reminder.how_often"),
            value: cadenceText(options[index]),
            lower: neighbor(false).map(cadenceText),
            higher: neighbor(true).map(cadenceText),
            identifier: "newPackReminderCadence",
            valueWraps: true
        ) { up in
            guard let next = neighbor(up) else { return }
            settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
            saveNewPackNudge { $0.cadence = next }
        }
    }

    private func cadenceText(_ cadence: ReminderSchedulePlanner.NewPackNudge.Cadence) -> String {
        switch cadence {
        case .once: string("settings.new_pack_reminder.cadence.once")
        case .dailyForThreeDays: string("settings.new_pack_reminder.cadence.daily_3_days")
        case .dailyForAWeek: string("settings.new_pack_reminder.cadence.daily_week")
        case .everyOtherDayForAWeek: string("settings.new_pack_reminder.cadence.every_other_day_week")
        }
    }

    private func saveNewPackNudge(_ change: (inout ReminderSchedulePlanner.NewPackNudge) -> Void) {
        var nudge = store.newPackNudge
        change(&nudge)
        withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
            ScheduleCriticalSettingChange.saveSettingsNewPackNudge(store: store, nudge: nudge)
        }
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
