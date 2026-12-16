//
//  SoundRecorder.swift
//  Pillie
//

import AVFoundation
import Foundation
import Observation
import os

/// Records the person's voice for a reminder sound: up to 30 seconds, with a
/// level per waveform bar for the live drawing. A call, Siri or leaving the
/// app stops it and keeps what was recorded.
@Observable
final class SoundRecorder {
    enum State: Equatable {
        case idle
        case recording
        case finished(URL)
        /// The microphone is off for Pillie in Settings.
        case denied
        case failed
    }

    /// Bars across the full 30 seconds, as the Record screen draws them.
    static let barCount = 44
    private static let tick: Duration = .milliseconds(50)
    /// Meter readings below this many decibels draw as a flat bar.
    private static let floorDecibels: Float = -50

    private(set) var state: State = .idle
    private(set) var elapsed: TimeInterval = 0
    /// 0...1 per bar; bars not reached yet are 0.
    private(set) var levels = [Float](repeating: 0, count: SoundRecorder.barCount)

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var meter: Task<Void, Never>?

    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    func start() async {
        guard state != .recording else { return }
        switch AVAudioApplication.shared.recordPermission {
        case .denied:
            state = .denied
            return
        case .undetermined:
            guard await AVAudioApplication.requestRecordPermission() else {
                state = .denied
                return
            }
        default:
            break
        }

        let url = SoundImport.workingDirectory.appendingPathComponent("\(UUID().uuidString)-recording.m4a")
        do {
            try FileManager.default.createDirectory(at: SoundImport.workingDirectory, withIntermediateDirectories: true)
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            let recorder = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: SoundImport.sampleRate,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            ])
            recorder.isMeteringEnabled = true
            guard recorder.record(forDuration: SoundTrim.maxLength) else {
                Self.logger.error("Pillie sound recorder did not start")
                restoreSession()
                state = .failed
                return
            }
            self.recorder = recorder
            elapsed = 0
            levels = [Float](repeating: 0, count: Self.barCount)
            state = .recording
            meter = Task { [weak self] in
                while !Task.isCancelled {
                    guard (try? await Task.sleep(for: Self.tick)) != nil else { return }
                    self?.sample()
                }
            }
        } catch {
            Self.logger.error("Pillie sound recorder failed to start: \(error.localizedDescription, privacy: .public)")
            restoreSession()
            state = .failed
        }
    }

    /// Keeps what was recorded. Safe to call at any time.
    func stop() {
        guard state == .recording, let recorder else { return }
        let url = recorder.url
        recorder.stop()
        finish(url)
    }

    /// Leaves without keeping anything.
    func cancel() {
        let url = recorder?.url
        recorder?.stop()
        meter?.cancel()
        meter = nil
        recorder = nil
        restoreSession()
        if let url {
            try? FileManager.default.removeItem(at: url)
        }
        state = .idle
    }

    private func sample() {
        guard state == .recording, let recorder else { return }
        // The recorder stops itself at 30 seconds, and the system pauses it
        // for a call or an alarm. Either way, what it has is kept.
        guard recorder.isRecording else {
            finish(recorder.url)
            return
        }
        recorder.updateMeters()
        elapsed = min(recorder.currentTime, SoundTrim.maxLength)
        let decibels = recorder.averagePower(forChannel: 0)
        let level = max(0, min(1, (decibels - Self.floorDecibels) / -Self.floorDecibels))
        let bar = min(Self.barCount - 1, Int(elapsed / SoundTrim.maxLength * Double(Self.barCount)))
        levels[bar] = max(levels[bar], level)
    }

    private func finish(_ url: URL) {
        meter?.cancel()
        meter = nil
        recorder = nil
        restoreSession()
        state = .finished(url)
    }

    private func restoreSession() {
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            try AVAudioSession.sharedInstance().setCategory(.ambient)
        } catch {
            Self.logger.error("Pillie sound recorder could not restore the session: \(error.localizedDescription, privacy: .public)")
        }
    }
}
