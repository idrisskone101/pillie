//
//  ReminderSoundPreviewPlayer.swift
//  Pillie
//

import AVFoundation
import Observation
import os

/// Plays one sound at a time in the Reminder sound sheet. The session is
/// `.ambient`, so the silent switch mutes it and music keeps playing under it.
@Observable
final class ReminderSoundPreviewPlayer {
    private(set) var playing: ReminderSoundChoice?
    private(set) var playingFile: URL?

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var finish: Task<Void, Never>?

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
        guard start(url, label: choice.storageValue) else { return }
        playing = choice
    }

    /// A rendered draft on the trim screen.
    func playFile(_ url: URL) {
        stop()
        guard start(url, label: url.lastPathComponent) else { return }
        playingFile = url
    }

    private func start(_ url: URL, label: String) -> Bool {
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient)
            try AVAudioSession.sharedInstance().setActive(true)
            let player = try AVAudioPlayer(contentsOf: url)
            guard player.play() else {
                os_log(.error, "Pillie reminder sound preview did not start: %{public}@", label)
                return false
            }
            self.player = player
            let duration = player.duration
            finish = Task { [weak self] in
                guard (try? await Task.sleep(for: .seconds(duration + 0.1))) != nil else { return }
                guard let self, self.player === player else { return }
                self.stop()
            }
            return true
        } catch {
            os_log(
                .error,
                "Pillie reminder sound preview failed: %{public}@ %{public}@",
                label,
                error.localizedDescription
            )
            return false
        }
    }

    func stop() {
        finish?.cancel()
        finish = nil
        player?.stop()
        player = nil
        playing = nil
        playingFile = nil
    }
}
