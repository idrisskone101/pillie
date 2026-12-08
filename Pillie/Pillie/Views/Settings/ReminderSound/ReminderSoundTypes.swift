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
        case .custom(let id):
            // A deleted sound plays the iPhone's sound, so it reads as that.
            return CustomSoundLibrary.shared.sound(id)?.name
                ?? PillieLocalization.string("reminder_sound.system", locale: locale)
        case .system:
            return PillieLocalization.string("reminder_sound.system", locale: locale)
        }
    }

    /// "13 sec · recorded".
    static func detail(_ sound: CustomSound, locale: Locale) -> String {
        PillieLocalization.formatted(
            "reminder_sound.custom.detail.\(sound.source.rawValue)",
            locale: locale,
            arguments: Int64(wholeSeconds(sound.duration))
        )
    }

    /// Lengths read in whole seconds, and never as zero.
    static func wholeSeconds(_ duration: TimeInterval) -> Int {
        max(1, Int(duration.rounded()))
    }

    /// "0:09".
    static func clock(_ seconds: TimeInterval, locale: Locale) -> String {
        Duration.seconds(Int(seconds)).formatted(Duration.TimeFormatStyle(pattern: .minuteSecond, locale: locale))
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

extension CustomSoundSource {
    /// The small title over "Pick the best part".
    var titleKey: String {
        switch self {
        case .record, .video, .file: "reminder_sound.add.source.\(rawValue).title"
        case .shared: "reminder_sound.shared.title"
        }
    }

    var defaultNameKey: String { "reminder_sound.custom.default_name.\(rawValue)" }
}

/// The Add screen's tiles, in grid order: two to a row, so a new way to add
/// a sound is one more case.
enum ReminderSoundAddTile: String, CaseIterable, Hashable {
    case record
    case video
    case file
    case friend

    var titleKey: String {
        self == .friend ? "reminder_sound.friend.tile.title" : "reminder_sound.add.source.\(rawValue).title"
    }

    var detailKey: String {
        self == .friend ? "reminder_sound.friend.tile.detail" : "reminder_sound.add.source.\(rawValue).detail"
    }
}

/// Where "Add your own sound" stands while it is open over the picker.
struct ReminderSoundAddFlow: Equatable {
    enum Step: Equatable {
        /// The coral screen with a tile per source.
        case sources
        case record
        /// Ask a friend: a link to send, and the friend records.
        case friend
        case trim(SoundDraft)
    }

    /// The tab the person came from: a saved sound is picked there.
    let tab: ReminderSoundTab
    var step: Step = .sources
    /// The tile the white screen grew from. Nil when there is none to shrink
    /// back into, and the screen fades instead.
    var origin: ReminderSoundAddTile?
}

/// A file opened in Pillie, between arriving and its trim screen.
enum ReminderSoundIncoming: Equatable {
    case preparing
    case failed(SoundImportError)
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
