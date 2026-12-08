//
//  SoundShareFile.swift
//  Pillie
//

import AVFoundation
import Foundation
import os

nonisolated enum SoundShareFileError: Error, Equatable {
    case failed
}

/// A recorded sound as an AAC `.m4a` a friend can send back: small enough
/// for any chat app, and any phone plays it. It lives in a temporary folder
/// of its own, so the file keeps its readable name.
nonisolated enum SoundShareFile {
    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    static var directory: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("ReminderSoundShare", isDirectory: true)
    }

    /// Encodes `rendered` to `<directory>/<uuid>/<baseName>.m4a`.
    @concurrent
    static func export(_ rendered: RenderedSound, baseName: String) async throws -> URL {
        let folder = directory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let output = folder.appendingPathComponent(baseName).appendingPathExtension("m4a")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try encode(rendered.url, to: output)
            return output
        } catch {
            logger.error("Pillie sound share export failed: \(error.localizedDescription, privacy: .public)")
            remove(folder)
            throw SoundShareFileError.failed
        }
    }

    /// Removes a shared file and its folder.
    static func discard(_ url: URL) {
        remove(url.deletingLastPathComponent())
    }

    private static func encode(_ source: URL, to destination: URL) throws {
        let input = try AVAudioFile(forReading: source)
        let format = input.processingFormat
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVEncoderBitRateKey: 96_000,
        ]
        // Closing the file writes the AAC header, so it lives only in this scope.
        let output = try AVAudioFile(
            forWriting: destination,
            settings: settings,
            commonFormat: format.commonFormat,
            interleaved: format.isInterleaved
        )
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8192) else {
            throw SoundShareFileError.failed
        }
        while input.framePosition < input.length {
            try input.read(into: buffer)
            guard buffer.frameLength > 0 else { break }
            try output.write(from: buffer)
        }
    }

    private static func remove(_ url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            logger.error("Pillie sound share could not remove a file: \(error.localizedDescription, privacy: .public)")
        }
    }
}
