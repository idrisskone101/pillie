//
//  SoundDraft.swift
//  Pillie
//

import Foundation

/// What "Pick the best part" edits before a sound is saved: a clip the app
/// owns, the part of it to keep, a voice effect and a name.
nonisolated struct SoundDraft: Hashable, Identifiable {
    let id: UUID
    /// Mono 44.1 kHz PCM in the app's temporary folder, written by `SoundImport`.
    let audioURL: URL
    let source: CustomSoundSource
    let duration: TimeInterval
    /// One bar per slice of the clip, 0...1, loudest bar at 1.
    let peaks: [Float]
    var trim: ClosedRange<TimeInterval>
    var effect: SoundEffect = .normal
    /// What the person typed; empty until they type.
    var name = ""

    init(audioURL: URL, source: CustomSoundSource, duration: TimeInterval, peaks: [Float]) {
        id = UUID()
        self.audioURL = audioURL
        self.source = source
        self.duration = duration
        self.peaks = peaks
        trim = SoundTrim.initial(duration: duration)
    }
}

/// The trim rules: a kept part is 0.5 to 30 seconds and inside the clip.
nonisolated enum SoundTrim {
    static let maxLength: TimeInterval = 30
    static let minLength: TimeInterval = 0.5

    /// The whole clip, or its first 30 seconds.
    static func initial(duration: TimeInterval) -> ClosedRange<TimeInterval> {
        0...max(0, min(duration, maxLength))
    }

    /// What a drag moved: one handle, or the whole window.
    enum Edit {
        case start
        case end
        case window
    }

    /// The one place the rules apply. A handle drag keeps the other edge where
    /// it is; a window drag keeps the length and slides it inside the clip.
    static func clamp(
        _ proposed: ClosedRange<TimeInterval>,
        editing edit: Edit,
        duration: TimeInterval
    ) -> ClosedRange<TimeInterval> {
        guard duration > minLength else { return 0...max(0, duration) }
        let longest = min(maxLength, duration)
        switch edit {
        case .start:
            let end = min(max(proposed.upperBound, minLength), duration)
            let start = min(max(proposed.lowerBound, end - longest, 0), end - minLength)
            return start...end
        case .end:
            let start = min(max(proposed.lowerBound, 0), duration - minLength)
            let end = max(min(proposed.upperBound, start + longest, duration), start + minLength)
            return start...end
        case .window:
            let length = min(max(proposed.upperBound - proposed.lowerBound, minLength), longest)
            let start = min(max(proposed.lowerBound, 0), duration - length)
            return start...(start + length)
        }
    }
}

/// The four voices on the trim screen. The same parameters drive the Listen
/// preview and the saved file, because both come from `SoundRender`.
nonisolated enum SoundEffect: String, CaseIterable, Hashable {
    case normal
    case chipmunk
    case deep
    case echo

    struct Parameters: Equatable {
        /// `AVAudioUnitTimePitch.pitch`, in cents. Zero skips the unit.
        var pitchCents: Float = 0
        /// `AVAudioUnitDelay` settings. A zero delay skips the unit.
        var delay: TimeInterval = 0
        /// Percent, as `AVAudioUnitDelay.feedback` takes it.
        var feedback: Float = 0
        /// Percent, as `AVAudioUnitDelay.wetDryMix` takes it.
        var wetDryMix: Float = 0
        /// Extra time rendered after the kept part: an echo rings on, and the
        /// pitch unit holds back a few milliseconds of output.
        var tail: TimeInterval = 0
    }

    var parameters: Parameters {
        switch self {
        case .normal: Parameters()
        case .chipmunk: Parameters(pitchCents: 700, tail: 0.15)
        case .deep: Parameters(pitchCents: -600, tail: 0.15)
        case .echo: Parameters(delay: 0.25, feedback: 35, wetDryMix: 35, tail: 1.2)
        }
    }

    var titleKey: String { "reminder_sound.effect.\(rawValue)" }
}
