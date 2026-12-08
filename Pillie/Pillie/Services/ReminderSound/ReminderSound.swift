//
//  ReminderSound.swift
//  Pillie
//

import Foundation

/// The sound a due reminder plays (Pillie+). Settings stores one value of
/// this shape; `choice(for:dueDayEpoch:)` is the one place that decides which
/// sound a given reminder gets.
struct ReminderSoundSettings: Codable, Equatable {
    var first: ReminderSoundChoice = .system
    /// "A new sound each day": the first reminder takes each day's sound from `mix`.
    var isShuffling = false
    var mix: Set<ReminderSoundChoice> = []
    var followUp: FollowUpSound = .sameAsFirst

    enum FollowUpSound: Hashable, Codable {
        /// Follow-ups play whatever the first reminder plays that day.
        case sameAsFirst
        case choice(ReminderSoundChoice)

        private static let sameAsFirstValue = "same_as_first"

        init(from decoder: any Decoder) throws {
            let value = try decoder.singleValueContainer().decode(String.self)
            self = value == Self.sameAsFirstValue ? .sameAsFirst : .choice(ReminderSoundChoice(storageValue: value))
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .sameAsFirst: try container.encode(Self.sameAsFirstValue)
            case .choice(let choice): try container.encode(choice.storageValue)
            }
        }
    }

    init() {}

    func choice(for slot: ReminderSoundSlot, dueDayEpoch: Int) -> ReminderSoundChoice {
        switch slot {
        case .first:
            let ordered = mix.sorted()
            guard isShuffling, !ordered.isEmpty else { return first }
            let count = ordered.count
            return ordered[(Self.dayNumber(dueDayEpoch) % count + count) % count]
        case .followUp:
            switch followUp {
            case .sameAsFirst: return choice(for: .first, dueDayEpoch: dueDayEpoch)
            case .choice(let choice): return choice
            }
        }
    }

    /// The settings once a sound is gone (a deleted own sound): the first
    /// reminder falls back to the iPhone sound, the mix loses it (and an empty
    /// mix stops shuffling), and follow-ups go back to the first reminder's sound.
    func removing(_ choice: ReminderSoundChoice) -> ReminderSoundSettings {
        var next = self
        if next.first == choice {
            next.first = .system
        }
        next.mix.remove(choice)
        if next.mix.isEmpty {
            next.isShuffling = false
        }
        if next.followUp == .choice(choice) {
            next.followUp = .sameAsFirst
        }
        return next
    }

    /// A count of days that goes up by one from each local day to the next.
    /// `dueDayEpoch` is a local midnight, so it is shifted by six hours before
    /// dividing: no time zone that keeps daylight saving has its midnight
    /// cross that boundary when its clocks change, so a 23 or 25 hour day
    /// never puts two days on one number.
    static func dayNumber(_ dueDayEpoch: Int) -> Int {
        let shifted = dueDayEpoch + 6 * 3_600
        return shifted >= 0 ? shifted / 86_400 : (shifted - 86_399) / 86_400
    }

    private enum CodingKeys: String, CodingKey {
        case first, isShuffling, mix, followUp
    }

    /// Each field falls back on its own, so a value written by a later version
    /// with one unreadable field keeps the rest.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        first = (try? container.decodeIfPresent(ReminderSoundChoice.self, forKey: .first)) ?? .system
        isShuffling = (try? container.decodeIfPresent(Bool.self, forKey: .isShuffling)) ?? false
        mix = Set((try? container.decodeIfPresent([ReminderSoundChoice].self, forKey: .mix)) ?? [])
        followUp = (try? container.decodeIfPresent(FollowUpSound.self, forKey: .followUp)) ?? .sameAsFirst
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(first, forKey: .first)
        try container.encode(isShuffling, forKey: .isShuffling)
        try container.encode(mix.sorted(), forKey: .mix)
        try container.encode(followUp, forKey: .followUp)
    }
}

/// Which reminder of the day a sound is for.
enum ReminderSoundSlot: Hashable {
    /// The day's reminder, a new-pack nudge, and a snoozed reminder firing again.
    case first
    /// Each follow-up after the first reminder.
    case followUp

    init(_ kind: ReminderSchedulePlanner.DueReminderKind) {
        switch kind {
        case .base, .snooze, .newPack: self = .first
        case .retry: self = .followUp
        }
    }
}

enum ReminderSoundChoice: Hashable, Codable, Comparable {
    /// The iPhone's own notification sound.
    case system
    case preset(PresetSound)
    /// A sound the person made, stored as `<uuid>.caf` in Library/Sounds.
    case custom(UUID)

    /// The stored form: "system", "preset:soft_chime", "custom:<uuid>".
    var storageValue: String {
        switch self {
        case .system: "system"
        case .preset(let sound): "preset:\(sound.rawValue)"
        case .custom(let id): "custom:\(id.uuidString)"
        }
    }

    /// Anything it cannot read, such as a preset that was removed, is `.system`.
    init(storageValue: String) {
        let parts = storageValue.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2 else {
            self = .system
            return
        }
        switch parts[0] {
        case "preset":
            self = PresetSound(rawValue: parts[1]).map { .preset($0) } ?? .system
        case "custom":
            self = UUID(uuidString: parts[1]).map { .custom($0) } ?? .system
        default:
            self = .system
        }
    }

    init(from decoder: any Decoder) throws {
        self.init(storageValue: try decoder.singleValueContainer().decode(String.self))
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(storageValue)
    }

    /// The order the picker lists them in: the iPhone sound, the presets as
    /// the table orders them, then the person's own sounds.
    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.sortKey < rhs.sortKey
    }

    private var sortKey: (Int, Int, String) {
        switch self {
        case .system: (0, 0, "")
        case .preset(let sound): (1, PresetSound.allCases.firstIndex(of: sound) ?? 0, "")
        case .custom(let id): (2, 0, id.uuidString)
        }
    }
}

/// The sounds that ship in the app. The raw value is the file stem in the
/// bundle; the case order is the order the picker shows within each group.
enum PresetSound: String, CaseIterable, Codable {
    case softChime = "soft_chime"
    case musicBox = "music_box"
    case harpGlint = "harp_glint"
    case kalimba
    case marimba
    case singingBowl = "singing_bowl"
    case songbird
    case waterDrop = "water_drop"
    case windChimes = "wind_chimes"
    case owl
    case bubblePop = "bubble_pop"
    case kittenMew = "kitten_mew"
    case puppyYip = "puppy_yip"
    case honk
    case dramaticSting = "dramatic_sting"
    case rubberDuck = "rubber_duck"
    case boing
    case slideWhistle = "slide_whistle"
    case sadTrombone = "sad_trombone"

    var group: PresetSoundGroup {
        switch self {
        case .softChime, .musicBox, .harpGlint, .kalimba, .marimba, .singingBowl: .calm
        case .songbird, .waterDrop, .windChimes, .owl: .nature
        case .bubblePop, .kittenMew, .puppyYip: .cute
        case .honk, .dramaticSting, .rubberDuck, .boing, .slideWhistle, .sadTrombone: .funny
        }
    }

    var nameKey: String { "reminder_sound.preset.\(rawValue)" }

    var fileName: String { "\(rawValue).caf" }
}

enum PresetSoundGroup: String, CaseIterable {
    case calm, nature, cute, funny

    var titleKey: String { "reminder_sound.group.\(rawValue)" }

    var sounds: [PresetSound] {
        PresetSound.allCases.filter { $0.group == self }
    }
}
