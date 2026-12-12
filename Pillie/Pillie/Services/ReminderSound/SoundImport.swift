//
//  SoundImport.swift
//  Pillie
//

import AVFoundation
import CoreMedia
import Foundation
import os

/// The boundary every sound comes in through: a recording, a video from
/// Photos, an audio file, and later a file shared into Pillie. It trusts
/// nothing about the input. It copies the file into the app's temporary
/// folder, checks it, and decodes it to mono PCM for the trim screen.
nonisolated enum SoundImport {
    /// Longer sources are refused before decoding: the trim screen can only
    /// show a waveform of so much, and decoding them takes too long.
    static let maxSourceLength: TimeInterval = 20 * 60
    static let sampleRate: Double = 44_100
    static let peakCount = 72

    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    /// The folder for drafts and previews. Nothing in it outlives the sheet.
    static var workingDirectory: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("ReminderSoundDrafts", isDirectory: true)
    }

    @concurrent
    static func prepare(_ url: URL, source: CustomSoundSource) async throws -> SoundDraft {
        let copy = try copyIn(url)
        defer { remove(copy) }

        let asset = AVURLAsset(url: copy)
        let track: AVAssetTrack
        let assetDuration: TimeInterval
        do {
            let isReadable = try await asset.load(.isReadable)
            let isProtected = try await asset.load(.hasProtectedContent)
            guard isReadable, !isProtected else { throw SoundImportError.unreadable }
            guard let first = try await asset.loadTracks(withMediaType: .audio).first else {
                throw SoundImportError.noAudioTrack
            }
            track = first
            assetDuration = try await asset.load(.duration).seconds
        } catch let error as SoundImportError {
            throw error
        } catch {
            logger.error("Pillie sound import could not read \(source.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
            throw SoundImportError.unreadable
        }
        guard assetDuration.isFinite else { throw SoundImportError.unreadable }
        guard assetDuration <= maxSourceLength else { throw SoundImportError.tooLong }
        guard assetDuration >= SoundTrim.minLength else { throw SoundImportError.tooShort }

        let decoded = workingDirectory.appendingPathComponent("\(UUID().uuidString).caf")
        do {
            let (frames, peaks) = try decode(asset: asset, track: track, expectedDuration: assetDuration, to: decoded)
            let duration = Double(frames) / sampleRate
            guard duration >= SoundTrim.minLength else { throw SoundImportError.tooShort }
            return SoundDraft(audioURL: decoded, source: source, duration: duration, peaks: peaks)
        } catch {
            remove(decoded)
            if error is CancellationError || error is SoundImportError { throw error }
            logger.error("Pillie sound import decode failed \(source.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
            throw SoundImportError.failed
        }
    }

    /// Removes a draft's audio once nobody needs it.
    static func discard(_ draft: SoundDraft) {
        remove(draft.audioURL)
    }

    /// Clears what a closed sheet or a crash left behind.
    static func clearWorkingDirectory() {
        remove(workingDirectory)
    }

    // MARK: - Steps

    private static func copyIn(_ url: URL) throws -> URL {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
        }
        let ext = url.pathExtension.isEmpty ? "dat" : url.pathExtension.lowercased()
        let copy = workingDirectory.appendingPathComponent("\(UUID().uuidString)-source.\(ext)")
        do {
            try FileManager.default.createDirectory(at: workingDirectory, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: url, to: copy)
        } catch {
            logger.error("Pillie sound import copy failed: \(error.localizedDescription, privacy: .public)")
            throw SoundImportError.unreadable
        }
        return copy
    }

    /// Reads the track as mono float PCM, writes it to `destination` as 16-bit
    /// PCM, and keeps the loudest sample of each slice for the waveform.
    private static func decode(
        asset: AVURLAsset,
        track: AVAssetTrack,
        expectedDuration: TimeInterval,
        to destination: URL
    ) throws -> (frames: Int, peaks: [Float]) {
        let reader: AVAssetReader
        do {
            reader = try AVAssetReader(asset: asset)
        } catch {
            throw SoundImportError.unreadable
        }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ])
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { throw SoundImportError.unreadable }
        reader.add(output)
        guard reader.startReading() else { throw SoundImportError.unreadable }
        defer {
            if reader.status == .reading { reader.cancelReading() }
        }

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            throw SoundImportError.failed
        }
        let file = try AVAudioFile(
            forWriting: destination,
            settings: SoundRender.pcmFileSettings,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )

        let expectedFrames = max(1, Int(expectedDuration * sampleRate))
        let slice = max(1, expectedFrames / peakCount)
        var peaks = [Float](repeating: 0, count: peakCount)
        var frames = 0

        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            let count = CMBlockBufferGetDataLength(block) / MemoryLayout<Float>.size
            guard count > 0,
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
                  let channel = buffer.floatChannelData?[0]
            else { continue }
            let status = CMBlockBufferCopyDataBytes(
                block,
                atOffset: 0,
                dataLength: count * MemoryLayout<Float>.size,
                destination: channel
            )
            guard status == kCMBlockBufferNoErr else { throw SoundImportError.failed }
            buffer.frameLength = AVAudioFrameCount(count)
            for offset in 0..<count {
                let bar = min(peakCount - 1, (frames + offset) / slice)
                peaks[bar] = max(peaks[bar], abs(channel[offset]))
            }
            try file.write(from: buffer)
            frames += count
        }
        guard reader.status == .completed else {
            if let error = reader.error {
                logger.error("Pillie sound import reader stopped: \(error.localizedDescription, privacy: .public)")
            }
            throw SoundImportError.unreadable
        }
        guard frames > 0 else { throw SoundImportError.noAudioTrack }
        let loudest = peaks.max() ?? 0
        return (frames, loudest > 0 ? peaks.map { $0 / loudest } : peaks)
    }

    private static func remove(_ url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            logger.error("Pillie sound import could not remove \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }
}

/// Why a picked file cannot become a reminder sound. Each case is one line
/// the Add screen shows.
nonisolated enum SoundImportError: Error, Equatable {
    case noAudioTrack
    /// It cannot be read, or it is copy protected.
    case unreadable
    case tooShort
    case tooLong
    /// Copying or decoding failed for a reason the person cannot fix by picking again.
    case failed

    var messageKey: String {
        switch self {
        case .noAudioTrack: "reminder_sound.import.error.no_audio"
        case .unreadable: "reminder_sound.import.error.unreadable"
        case .tooShort: "reminder_sound.import.error.too_short"
        case .tooLong: "reminder_sound.import.error.too_long"
        case .failed: "reminder_sound.import.error.failed"
        }
    }
}
