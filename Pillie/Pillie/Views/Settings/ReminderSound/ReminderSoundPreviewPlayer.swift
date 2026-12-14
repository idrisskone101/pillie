//
//  ReminderSoundPreviewPlayer.swift
//  Pillie
//

import AVFoundation
import Observation
import os

/// Plays one sound at a time in the Reminder sound sheet. The session is
/// `.playback`, so a preview plays with the silent switch on, the way someone picking a sound
/// expects. It mixes with others, so music keeps playing under it.
///
/// Starting a sound waits on the audio server, about 150 ms the first time in a launch, so the
/// sound starts on a queue of its own: the row shows it playing at once and the tap never waits.
@Observable
final class ReminderSoundPreviewPlayer {
    private(set) var playing: ReminderSoundChoice?
    private(set) var playingFile: URL?

    @ObservationIgnored private let output = PreviewOutput()
    @ObservationIgnored private var finish: Task<Void, Never>?
    /// Counts starts and stops, so a sound that started late or ended is not mistaken for the current one.
    @ObservationIgnored private var generation = 0

    func toggle(_ choice: ReminderSoundChoice) {
        if playing == choice {
            stop()
        } else {
            play(choice)
        }
    }

    /// The iPhone's own sound has no file to preview, so it only stops what is playing.
    func play(_ choice: ReminderSoundChoice) {
        stop()
        guard let url = ReminderSoundFile.previewURL(for: choice) else { return }
        start(url, label: choice.storageValue)
        playing = choice
    }

    /// A rendered draft on the trim screen.
    func playFile(_ url: URL) {
        stop()
        start(url, label: url.lastPathComponent)
        playingFile = url
    }

    /// Readies the audio stack while the sheet opens, so the first tap plays as quickly as the rest.
    func warmUp() {
        guard let url = ReminderSoundFile.previewURL(for: .preset(.softChime)) else { return }
        output.warmUp(with: url)
    }

    func stop() {
        generation += 1
        finish?.cancel()
        finish = nil
        output.stop()
        playing = nil
        playingFile = nil
    }

    /// The sheet is closing. The session goes back to how the rest of the app expects it,
    /// so `.playback` does not outlive the previews.
    func close() {
        stop()
        output.rest()
    }

    private func start(_ url: URL, label: String) {
        generation += 1
        let started = generation
        output.play(url, label: label) { duration in
            Task { @MainActor [weak self] in
                guard let self, self.generation == started else { return }
                guard let duration else { return self.stop() }
                self.finish = Task { [weak self] in
                    guard (try? await Task.sleep(for: .seconds(duration + 0.1))) != nil else { return }
                    guard let self, self.generation == started else { return }
                    self.stop()
                }
            }
        }
    }
}

/// The audio itself. Everything here runs in order on one queue, which alone touches the player.
private nonisolated final class PreviewOutput: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.idrisskone.pillie.sound-preview", qos: .userInitiated)
    private var player: AVAudioPlayer?

    /// Loads the audio stack by preparing `url` once, without playing it.
    func warmUp(with url: URL) {
        queue.async {
            do {
                try Self.setPlaybackCategory()
                _ = try AVAudioPlayer(contentsOf: url).prepareToPlay()
            } catch {
                os_log(.error, "Pillie reminder sound warm-up failed: %{public}@", error.localizedDescription)
            }
        }
    }

    /// `started` gets the sound's length, or nil when it did not start.
    func play(_ url: URL, label: String, started: @escaping @Sendable (TimeInterval?) -> Void) {
        queue.async { [self] in
            player?.stop()
            player = nil
            do {
                try Self.setPlaybackCategory()
                try AVAudioSession.sharedInstance().setActive(true)
                let player = try AVAudioPlayer(contentsOf: url)
                guard player.play() else {
                    os_log(.error, "Pillie reminder sound preview did not start: %{public}@", label)
                    return started(nil)
                }
                self.player = player
                started(player.duration)
            } catch {
                os_log(
                    .error,
                    "Pillie reminder sound preview failed: %{public}@ %{public}@",
                    label,
                    error.localizedDescription
                )
                started(nil)
            }
        }
    }

    func stop() {
        queue.async { [self] in
            player?.stop()
            player = nil
        }
    }

    func rest() {
        queue.async {
            do {
                try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                try AVAudioSession.sharedInstance().setCategory(.ambient)
            } catch {
                os_log(.error, "Pillie reminder sound preview could not rest the session: %{public}@", error.localizedDescription)
            }
        }
    }

    /// Warm-up and play share one category, so the first preview sounds like the rest.
    private static func setPlaybackCategory() throws {
        try AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
    }
}
