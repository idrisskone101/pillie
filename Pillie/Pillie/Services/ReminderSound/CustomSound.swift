//
//  CustomSound.swift
//  Pillie
//

import Foundation

/// A reminder sound the person made (Pillie+). Its audio is `<id>.caf` in
/// Library/Sounds, the file `ReminderSoundFile` resolves for `.custom(id)`.
nonisolated struct CustomSound: Codable, Identifiable, Hashable {
    let id: UUID
    var name: String
    let duration: TimeInterval
    let source: CustomSoundSource
    let createdAt: Date

    /// Names are trimmed and kept short so they fit a row. An empty name
    /// takes `fallback`.
    static let nameLimit = 40

    static func resolvedName(_ typed: String, fallback: String) -> String {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return fallback }
        return String(trimmed.prefix(nameLimit))
    }
}

/// Where a sound came from.
nonisolated enum CustomSoundSource: String, Codable, CaseIterable, Hashable {
    case record
    case video
    case file
    /// A file someone sent and the person opened in Pillie.
    case shared

    /// A source written by a later version reads as a file.
    init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = CustomSoundSource(rawValue: raw) ?? .file
    }
}

/// The library's index file: every sound's metadata, newest first.
nonisolated struct CustomSoundIndex: Codable, Equatable {
    var sounds: [CustomSound]
}

/// What loading the library keeps, given the index and the audio files on disk.
/// The audio and the index are written in two steps, so a crash between them
/// leaves either an entry with no file or a file with no entry; both heal here.
nonisolated struct CustomSoundReconcile: Equatable {
    /// Entries whose file is there, newest first, one per id.
    let kept: [CustomSound]
    /// Entries whose file is gone.
    let dropped: [CustomSound]
    /// `<uuid>.caf` files no kept entry names. Other files are left alone.
    let orphans: [String]

    init(index: [CustomSound], fileNames: Set<String>) {
        var seen = Set<UUID>()
        var kept: [CustomSound] = []
        var dropped: [CustomSound] = []
        for sound in index where seen.insert(sound.id).inserted {
            if fileNames.contains(ReminderSoundFile.customFileName(sound.id)) {
                kept.append(sound)
            } else {
                dropped.append(sound)
            }
        }
        self.kept = kept.sorted { $0.createdAt > $1.createdAt }
        self.dropped = dropped
        let keptNames = Set(self.kept.map { ReminderSoundFile.customFileName($0.id) })
        orphans = fileNames
            .filter { name in
                name.hasSuffix(".caf")
                    && UUID(uuidString: String(name.dropLast(4))) != nil
                    && !keptNames.contains(name)
            }
            .sorted()
    }
}
