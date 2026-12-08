//
//  CustomSoundLibrary.swift
//  Pillie
//

import Foundation
import Observation
import os

/// The person's own reminder sounds (Pillie+). The audio sits in
/// Library/Sounds, where notifications play it from; the index is one JSON
/// file in Application Support, so Library/Sounds holds only audio.
///
/// Every change writes the audio and the index in an order that a crash can
/// only leave as an orphan file or an entry with no file, and `load()` heals both.
@Observable
final class CustomSoundLibrary {
    static let shared = CustomSoundLibrary()

    /// Newest first.
    private(set) var sounds: [CustomSound] = []

    @ObservationIgnored private let soundsDirectory: URL?
    @ObservationIgnored private let indexURL: URL?

    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    init(
        soundsDirectory: URL? = ReminderSoundFile.librarySoundsDirectory,
        indexURL: URL? = CustomSoundLibrary.defaultIndexURL
    ) {
        self.soundsDirectory = soundsDirectory
        self.indexURL = indexURL
        load()
    }

    func sound(_ id: UUID) -> CustomSound? {
        sounds.first { $0.id == id }
    }

    /// Moves a rendered file into Library/Sounds and lists it first.
    @discardableResult
    func add(renderedFile: URL, name: String, duration: TimeInterval, source: CustomSoundSource) throws -> CustomSound {
        guard let soundsDirectory else { throw CustomSoundLibraryError.unavailable }
        let sound = CustomSound(id: UUID(), name: name, duration: duration, source: source, createdAt: Date())
        let destination = soundsDirectory.appendingPathComponent(ReminderSoundFile.customFileName(sound.id))
        do {
            try FileManager.default.createDirectory(at: soundsDirectory, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: renderedFile, to: destination)
        } catch {
            Self.logger.error("Pillie custom sound add failed moving \(sound.id.uuidString, privacy: .public): \(error.localizedDescription, privacy: .public)")
            throw CustomSoundLibraryError.writeFailed
        }
        let next = [sound] + sounds
        do {
            try writeIndex(next)
        } catch {
            removeFile(destination, for: sound.id)
            throw error
        }
        sounds = next
        return sound
    }

    func rename(_ id: UUID, to name: String) throws {
        guard let index = sounds.firstIndex(where: { $0.id == id }) else { return }
        var next = sounds
        next[index].name = CustomSound.resolvedName(name, fallback: sounds[index].name)
        guard next != sounds else { return }
        try writeIndex(next)
        sounds = next
    }

    /// The index forgets it first, so a crash before the file goes leaves an
    /// orphan that the next load removes.
    func delete(_ id: UUID) throws {
        guard sounds.contains(where: { $0.id == id }) else { return }
        let next = sounds.filter { $0.id != id }
        try writeIndex(next)
        sounds = next
        if let soundsDirectory {
            removeFile(soundsDirectory.appendingPathComponent(ReminderSoundFile.customFileName(id)), for: id)
        }
    }

    // MARK: - Disk

    private func load() {
        guard let soundsDirectory, let indexURL else {
            Self.logger.error("Pillie custom sound library has no directory")
            return
        }
        let fileNames = Set((try? FileManager.default.contentsOfDirectory(atPath: soundsDirectory.path)) ?? [])
        let index: [CustomSound]
        let indexIsTrusted: Bool
        if FileManager.default.fileExists(atPath: indexURL.path) {
            do {
                index = try JSONDecoder().decode(CustomSoundIndex.self, from: Data(contentsOf: indexURL)).sounds
                indexIsTrusted = true
            } catch {
                // An unreadable index must not cost the person their files.
                Self.logger.error("Pillie custom sound index unreadable: \(error.localizedDescription, privacy: .public)")
                index = []
                indexIsTrusted = false
            }
        } else {
            index = []
            indexIsTrusted = true
        }

        let reconcile = CustomSoundReconcile(index: index, fileNames: fileNames)
        sounds = reconcile.kept
        guard indexIsTrusted else { return }
        if !reconcile.dropped.isEmpty {
            do {
                try writeIndex(reconcile.kept)
            } catch {
                return
            }
        }
        for name in reconcile.orphans {
            let url = soundsDirectory.appendingPathComponent(name)
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                Self.logger.error("Pillie custom sound orphan not removed \(name, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func writeIndex(_ sounds: [CustomSound]) throws {
        guard let indexURL else { throw CustomSoundLibraryError.unavailable }
        do {
            try FileManager.default.createDirectory(
                at: indexURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try JSONEncoder().encode(CustomSoundIndex(sounds: sounds)).write(to: indexURL, options: .atomic)
        } catch {
            Self.logger.error("Pillie custom sound index write failed: \(error.localizedDescription, privacy: .public)")
            throw CustomSoundLibraryError.writeFailed
        }
    }

    private func removeFile(_ url: URL, for id: UUID) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            Self.logger.error("Pillie custom sound file not removed \(id.uuidString, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    nonisolated static var defaultIndexURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("ReminderSounds", isDirectory: true)
            .appendingPathComponent("index.json")
    }
}

nonisolated enum CustomSoundLibraryError: Error {
    /// The app's Library or Application Support folder could not be found.
    case unavailable
    case writeFailed
}
