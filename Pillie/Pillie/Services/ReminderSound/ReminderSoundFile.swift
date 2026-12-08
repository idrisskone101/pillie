//
//  ReminderSoundFile.swift
//  Pillie
//

import Foundation
import UserNotifications

/// Turns a sound choice into what a notification plays. A preset lives in the
/// app bundle; a person's own sound lives in Library/Sounds, where iOS also
/// looks for notification sounds.
nonisolated enum ReminderSoundFile {
    /// The file name a notification plays, or nil for the iPhone's own sound.
    /// An own sound whose file is gone falls back to the iPhone's sound.
    static func name(
        for choice: ReminderSoundChoice,
        customSoundExists: (UUID) -> Bool = ReminderSoundFile.librarySoundExists
    ) -> String? {
        switch choice {
        case .system:
            return nil
        case .preset(let sound):
            return sound.fileName
        case .custom(let id):
            return customSoundExists(id) ? customFileName(id) : nil
        }
    }

    static func notificationSound(named name: String?) -> UNNotificationSound {
        name.map { UNNotificationSound(named: UNNotificationSoundName($0)) } ?? .default
    }

    /// Where a sound plays from in the picker's preview, or nil for the iPhone's sound.
    static func previewURL(for choice: ReminderSoundChoice) -> URL? {
        switch choice {
        case .system:
            return nil
        case .preset(let sound):
            return Bundle.main.url(forResource: sound.rawValue, withExtension: "caf")
        case .custom(let id):
            return librarySoundsDirectory?.appendingPathComponent(customFileName(id))
        }
    }

    static func librarySoundExists(_ id: UUID) -> Bool {
        guard let url = librarySoundsDirectory?.appendingPathComponent(customFileName(id)) else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    private static func customFileName(_ id: UUID) -> String {
        "\(id.uuidString).caf"
    }

    private static var librarySoundsDirectory: URL? {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Sounds", isDirectory: true)
    }
}
