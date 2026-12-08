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
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient)
            try AVAudioSession.sharedInstance().setActive(true)
            let player = try AVAudioPlayer(contentsOf: url)
            guard player.play() else {
                os_log(.error, "Pillie reminder sound preview did not start: %{public}@", choice.storageValue)
                return
            }
            self.player = player
            playing = choice
            let duration = player.duration
            finish = Task { [weak self] in
                guard (try? await Task.sleep(for: .seconds(duration + 0.1))) != nil else { return }
                guard let self, self.playing == choice else { return }
                self.stop()
            }
        } catch {
            os_log(
                .error,
                "Pillie reminder sound preview failed: %{public}@ %{public}@",
                choice.storageValue,
                error.localizedDescription
            )
        }
    }

    func stop() {
        finish?.cancel()
        finish = nil
        player?.stop()
        player = nil
        playing = nil
    }
}
