//
//  SoundRender.swift
//  Pillie
//

import AVFoundation
import Foundation
import os

/// Turns a draft into the file a notification plays: the kept part, through
/// the effect, as mono 44.1 kHz 16-bit PCM in a `.caf` (iOS plays up to 30
/// seconds of it), peak normalised with short fades so it starts and ends
/// without a click. Listen plays this same file, so the preview is the sound.
nonisolated enum SoundRender {
    static var pcmFileSettings: [String: Any] {
        [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: SoundImport.sampleRate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
    }

    /// About -1 dBFS.
    static let targetPeak: Float = 0.89
    /// A near-silent clip is lifted at most this much, so it does not turn into hiss.
    static let maxGain: Float = 16
    static let fade: TimeInterval = 0.01
    private static let renderChunk: AVAudioFrameCount = 4_096
    private static let maxStalls = 64

    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    @concurrent
    static func render(_ draft: SoundDraft) async throws -> RenderedSound {
        do {
            let kept = try readKept(draft)
            try Task.checkCancellation()
            let shaped = try applyEffect(draft.effect, to: kept)
            try Task.checkCancellation()
            finish(shaped)
            let url = SoundImport.workingDirectory.appendingPathComponent("\(UUID().uuidString)-render.caf")
            try write(shaped, to: url)
            return RenderedSound(url: url, duration: Double(shaped.frameLength) / SoundImport.sampleRate)
        } catch {
            if error is CancellationError { throw error }
            logger.error("Pillie sound render failed \(draft.effect.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
            throw SoundRenderError.failed
        }
    }

    // MARK: - Steps

    private static func readKept(_ draft: SoundDraft) throws -> AVAudioPCMBuffer {
        let file = try AVAudioFile(forReading: draft.audioURL, commonFormat: .pcmFormatFloat32, interleaved: false)
        let rate = file.processingFormat.sampleRate
        let start = AVAudioFramePosition(draft.trim.lowerBound * rate)
        let length = AVAudioFrameCount(max(0, min(
            (draft.trim.upperBound - draft.trim.lowerBound) * rate,
            Double(file.length - start)
        )))
        guard length > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: length)
        else { throw SoundRenderError.failed }
        file.framePosition = start
        try file.read(into: buffer, frameCount: length)
        return buffer
    }

    /// Offline manual rendering, as in Apple's "Performing offline audio
    /// processing": player, one effect unit, main mixer, all in the clip's format.
    private static func applyEffect(_ effect: SoundEffect, to input: AVAudioPCMBuffer) throws -> AVAudioPCMBuffer {
        let parameters = effect.parameters
        let unit: AVAudioUnit
        if parameters.pitchCents != 0 {
            let pitch = AVAudioUnitTimePitch()
            pitch.pitch = parameters.pitchCents
            unit = pitch
        } else if parameters.delay > 0 {
            let delay = AVAudioUnitDelay()
            delay.delayTime = parameters.delay
            delay.feedback = parameters.feedback
            delay.wetDryMix = parameters.wetDryMix
            unit = delay
        } else {
            return input
        }

        let format = input.format
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.attach(unit)
        engine.connect(player, to: unit, format: format)
        engine.connect(unit, to: engine.mainMixerNode, format: format)
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: renderChunk)
        try engine.start()
        defer {
            player.stop()
            engine.stop()
        }
        player.scheduleBuffer(input, completionHandler: nil)
        player.play()

        let maxFrames = AVAudioFrameCount(SoundTrim.maxLength * format.sampleRate)
        let total = min(input.frameLength + AVAudioFrameCount(parameters.tail * format.sampleRate), maxFrames)
        guard let output = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: total),
              let chunk = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: engine.manualRenderingMaximumFrameCount),
              let source = chunk.floatChannelData?[0],
              let target = output.floatChannelData?[0]
        else { throw SoundRenderError.failed }

        var stalls = 0
        while output.frameLength < total {
            let want = min(chunk.frameCapacity, total - output.frameLength)
            switch try engine.renderOffline(want, to: chunk) {
            case .success:
                let got = Int(chunk.frameLength)
                (target + Int(output.frameLength)).update(from: source, count: got)
                output.frameLength += chunk.frameLength
            case .insufficientDataFromInputNode, .cannotDoInCurrentContext:
                stalls += 1
                guard stalls < Self.maxStalls else { throw SoundRenderError.failed }
            case .error:
                throw SoundRenderError.failed
            @unknown default:
                throw SoundRenderError.failed
            }
        }
        return output
    }

    /// Peak normalise, then fade both ends.
    private static func finish(_ buffer: AVAudioPCMBuffer) {
        guard let samples = buffer.floatChannelData?[0] else { return }
        let count = Int(buffer.frameLength)
        var peak: Float = 0
        for index in 0..<count {
            peak = max(peak, abs(samples[index]))
        }
        let gain = peak > 0 ? min(targetPeak / peak, maxGain) : 1
        let fadeFrames = min(count / 2, Int(fade * buffer.format.sampleRate))
        for index in 0..<count {
            var value = samples[index] * gain
            if fadeFrames > 0 {
                if index < fadeFrames {
                    value *= Float(index) / Float(fadeFrames)
                } else if index >= count - fadeFrames {
                    value *= Float(count - 1 - index) / Float(fadeFrames)
                }
            }
            samples[index] = value
        }
    }

    private static func write(_ buffer: AVAudioPCMBuffer, to url: URL) throws {
        try FileManager.default.createDirectory(at: SoundImport.workingDirectory, withIntermediateDirectories: true)
        let file = try AVAudioFile(
            forWriting: url,
            settings: pcmFileSettings,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )
        try file.write(from: buffer)
    }
}

/// A finished sound file and how long it plays.
nonisolated struct RenderedSound: Equatable {
    let url: URL
    let duration: TimeInterval
}

nonisolated enum SoundRenderError: Error {
    case failed
}
