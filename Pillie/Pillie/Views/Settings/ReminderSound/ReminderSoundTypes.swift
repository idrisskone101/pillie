//
//  ReminderSoundTypes.swift
//  Pillie
//

import Foundation

/// The two halves of the Reminder sound sheet.
enum ReminderSoundTab: CaseIterable, Hashable {
    case first
    case followUps

    var slot: ReminderSoundSlot {
        switch self {
        case .first: .first
        case .followUps: .followUp
        }
    }

    var titleKey: String {
        switch self {
        case .first: "reminder_sound.tab.first"
        case .followUps: "reminder_sound.tab.follow_ups"
        }
    }

    /// Ends the tab's accessibility identifier: `reminderSoundTabFirst`.
    var identifierSuffix: String {
        switch self {
        case .first: "First"
        case .followUps: "FollowUps"
        }
    }
}

/// What the picker changes when a row is tapped. Each returns the new value,
/// which the sheet saves.
extension ReminderSoundSettings {
    func isSelected(_ choice: ReminderSoundChoice, on tab: ReminderSoundTab) -> Bool {
        switch tab {
        case .first: isShuffling ? mix.contains(choice) : first == choice
        case .followUps: followUp == .choice(choice)
        }
    }

    /// With shuffle on, a first-reminder row adds the sound to the mix or
    /// takes it out; the last sound in the mix stays.
    func selecting(_ choice: ReminderSoundChoice, on tab: ReminderSoundTab) -> ReminderSoundSettings {
        var next = self
        switch tab {
        case .first where isShuffling:
            if mix.contains(choice) {
                guard mix.count > 1 else { return self }
                next.mix.remove(choice)
            } else {
                next.mix.insert(choice)
            }
        case .first:
            next.first = choice
        case .followUps:
            next.followUp = .choice(choice)
        }
        return next
    }

    func followingFirst() -> ReminderSoundSettings {
        var next = self
        next.followUp = .sameAsFirst
        return next
    }

    /// Turning shuffle on with nothing in the mix starts it with the current sound.
    func shuffling(_ isOn: Bool) -> ReminderSoundSettings {
        var next = self
        next.isShuffling = isOn
        if isOn, next.mix.isEmpty {
            next.mix = [first]
        }
        return next
    }
}

/// The words the picker and the Settings row show for a sound.
enum ReminderSoundNames {
    static func name(_ choice: ReminderSoundChoice, locale: Locale) -> String {
        switch choice {
        case .preset(let sound):
            return PillieLocalization.string(sound.nameKey, locale: locale)
        // Nothing records an own sound yet, so the only one there can be has
        // no file and plays the iPhone's sound.
        case .system, .custom:
            return PillieLocalization.string("reminder_sound.system", locale: locale)
        }
    }

    /// The first reminder's sound, or "Shuffle".
    static func firstReminder(_ settings: ReminderSoundSettings, locale: Locale) -> String {
        settings.isShuffling
            ? PillieLocalization.string("reminder_sound.shuffle.title", locale: locale)
            : name(settings.first, locale: locale)
    }

    /// Ends the row's accessibility identifier: `reminderSound_soft_chime`.
    static func identifierSuffix(_ choice: ReminderSoundChoice) -> String {
        switch choice {
        case .system: "system"
        case .preset(let sound): sound.rawValue
        case .custom(let id): id.uuidString
        }
    }
}

/// "Send me a test": the words a real reminder in that slot would carry today.
enum ReminderSoundTest {
    static let delay: TimeInterval = 5

    static func copy(
        for slot: ReminderSoundSlot,
        store: PillStore,
        isPlus: Bool
    ) -> (title: String, body: String) {
        let action = store.dueAction(on: store.today)
            ?? DoseScheduleEngine.nextDueActions(from: store.today, limit: 1, pack: store.pack).first
        switch (slot, action) {
        case (.first, let action?):
            return (
                CustomReminderCopy.effective(
                    custom: store.customDueReminderTitle,
                    default: action.reminderTitle,
                    cap: CustomReminderCopy.titleCap,
                    isPlus: isPlus
                ),
                CustomReminderCopy.effective(
                    custom: store.customDueReminderBody,
                    default: action.reminderBody,
                    cap: CustomReminderCopy.bodyCap,
                    isPlus: isPlus
                )
            )
        case (.first, nil), (.followUp, _):
            return (
                CustomReminderCopy.effective(
                    custom: store.customRetryReminderTitle,
                    default: NotificationManager.defaultRetryTitle,
                    cap: CustomReminderCopy.titleCap,
                    isPlus: isPlus
                ),
                CustomReminderCopy.effective(
                    custom: store.customRetryReminderBody,
                    default: NotificationManager.defaultRetryBody,
                    cap: CustomReminderCopy.bodyCap,
                    isPlus: isPlus
                )
            )
        }
    }
}
