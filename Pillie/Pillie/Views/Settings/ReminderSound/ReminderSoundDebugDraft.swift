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

/// `pillie://debug/sound-shared?preset=<name>[&kind=text|m4a]`: a sound file
/// sent by someone, opened in Pillie. It writes a bundled sound to a
/// temporary file with a messy name, a text file named like a voice memo, or
/// the `.m4a` recorder mode sends, and hands it to the same router a real
/// file goes through.
enum ReminderSoundDebugShared {
    enum Kind: String {
        case audio
        case text
        /// What recorder mode shares: "Take your pill bestie.m4a".
        case m4a
    }

    private static var folder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("IncomingDebug", isDirectory: true)
    }

    static func write(_ preset: PresetSound, kind: Kind) async throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let bundled = Bundle.main.url(forResource: preset.rawValue, withExtension: "caf") else {
            throw CocoaError(.fileNoSuchFile)
        }
        switch kind {
        case .audio:
            let file = folder.appendingPathComponent("..\(preset.rawValue.capitalized)  voice..memo.caf")
            try? FileManager.default.removeItem(at: file)
            try FileManager.default.copyItem(at: bundled, to: file)
            return file
        case .text:
            let file = folder.appendingPathComponent("Voice memo.m4a")
            try Data("This is not a sound.".utf8).write(to: file)
            return file
        case .m4a:
            let shared = try await SoundShareFile.export(
                RenderedSound(url: bundled, duration: 0),
                baseName: "Take your pill bestie"
            )
            defer { SoundShareFile.discard(shared) }
            let file = folder.appendingPathComponent(shared.lastPathComponent)
            try? FileManager.default.removeItem(at: file)
            try FileManager.default.copyItem(at: shared, to: file)
            return file
        }
    }
}

extension Notification.Name {
    static let pillieDebugOpenSoundDraft = Notification.Name("pillieDebugOpenSoundDraft")
}
#endif
