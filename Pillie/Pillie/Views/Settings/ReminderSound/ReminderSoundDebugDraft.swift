//
//  ReminderSoundDebugDraft.swift
//  Pillie
//

#if DEBUG
import Foundation

/// `pillie://debug/sound-draft?preset=<name>`: a simulator has no microphone,
/// and its Photos and Files pickers are hard to drive, so this opens Settings >
/// Reminder sound on "Pick the best part" with a bundled sound, prepared
/// through the real `SoundImport.prepare`.
enum ReminderSoundDebugDraft {
    private static var pending: PresetSound?

    /// Asks Settings to open the sheet; the sheet takes the preset when it appears.
    static func request(_ preset: PresetSound) {
        pending = preset
        NotificationCenter.default.post(name: .pillieDebugOpenSoundDraft, object: nil)
    }

    static func take() -> PresetSound? {
        defer { pending = nil }
        return pending
    }
}

extension Notification.Name {
    static let pillieDebugOpenSoundDraft = Notification.Name("pillieDebugOpenSoundDraft")
}
#endif
