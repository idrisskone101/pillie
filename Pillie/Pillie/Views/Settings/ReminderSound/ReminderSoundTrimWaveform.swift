//
//  ReminderSoundTrimWaveform.swift
//  Pillie
//

import SwiftUI

/// The clip's waveform with the part to keep framed in a window. Either
/// handle moves one edge and the window body moves both, under the finger
/// point for point; `SoundTrim.clamp` keeps every position legal.
struct ReminderSoundTrimWaveform: View {
    let peaks: [Float]
    let duration: TimeInterval
    @Binding var trim: ClosedRange<TimeInterval>

    @Environment(\.locale) private var locale

    /// Where the trim stood when the current drag began.
    @State private var dragStart: ClosedRange<TimeInterval>?

    private static let handleWidth: CGFloat = 13
    private static let border: CGFloat = 3
    /// One VoiceOver step.
    private static let step: TimeInterval = 1

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let track = max(1, width - 2 * Self.handleWidth)
            let x = { (time: TimeInterval) in Self.handleWidth + track * CGFloat(time / max(duration, 0.001)) }
            let left = x(trim.lowerBound) - Self.handleWidth
            let right = x(trim.upperBound) + Self.handleWidth
            let secondsPerPoint = duration / Double(track)

            ZStack(alignment: .topLeading) {
                bars(height: height, x: x)
                window(width: right - left, height: height, secondsPerPoint: secondsPerPoint)
                    .offset(x: left)
            }
        }
        .frame(height: 96)
    }

    private func bars(height: CGFloat, x: @escaping (TimeInterval) -> CGFloat) -> some View {
        Canvas { context, size in
            let count = peaks.count
            guard count > 0 else { return }
            for (index, peak) in peaks.enumerated() {
                let time = duration * (Double(index) + 0.5) / Double(count)
                let inside = trim.contains(time)
                let barHeight = inside ? max(4, CGFloat(peak) * 66) : max(2, CGFloat(peak) * 30)
                let center = x(time)
                let rect = CGRect(x: center - 1.5, y: (size.height - barHeight) / 2, width: 3, height: barHeight)
                context.fill(
                    Path(roundedRect: rect, cornerRadius: 1.5),
                    with: .color(inside ? PillieTheme.textPrimary : ReminderSoundWaveColor.idle)
                )
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }

    private func window(width: CGFloat, height: CGFloat, secondsPerPoint: TimeInterval) -> some View {
        HStack(spacing: 0) {
            handle(.start, secondsPerPoint: secondsPerPoint)
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(drag(.window, secondsPerPoint: secondsPerPoint))
            handle(.end, secondsPerPoint: secondsPerPoint)
        }
        .frame(width: width, height: height)
        .background(PillieTheme.coralFaded)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(PillieTheme.patchChangeRose, lineWidth: Self.border)
                .allowsHitTesting(false)
        }
        .accessibilityRepresentation {
            windowAccessibility
        }
    }

    private func handle(_ edit: SoundTrim.Edit, secondsPerPoint: TimeInterval) -> some View {
        ZStack {
            PillieTheme.patchChangeRose
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.white)
                .frame(width: 3, height: 22)
        }
        .frame(width: Self.handleWidth)
        .frame(maxHeight: .infinity)
        // A wider grab area than the 13 pt the handle draws.
        .contentShape(Rectangle().inset(by: -12))
        .gesture(drag(edit, secondsPerPoint: secondsPerPoint))
    }

    private func drag(_ edit: SoundTrim.Edit, secondsPerPoint: TimeInterval) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = dragStart ?? trim
                if dragStart == nil { dragStart = trim }
                let shift = Double(value.translation.width) * secondsPerPoint
                let proposed: ClosedRange<TimeInterval> = switch edit {
                case .start: (start.lowerBound + shift)...max(start.lowerBound + shift, start.upperBound)
                case .end: start.lowerBound...max(start.lowerBound, start.upperBound + shift)
                case .window: (start.lowerBound + shift)...(start.upperBound + shift)
                }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    trim = SoundTrim.clamp(proposed, editing: edit, duration: duration)
                }
            }
            .onEnded { _ in dragStart = nil }
    }

    /// VoiceOver: the window, and each handle, are adjustable a second at a time.
    private var windowAccessibility: some View {
        VStack {
            adjustable(
                label: string("reminder_sound.trim.window"),
                value: PillieLocalization.formatted(
                    "reminder_sound.trim.window.value",
                    locale: locale,
                    arguments: ReminderSoundNames.clock(trim.lowerBound, locale: locale),
                    ReminderSoundNames.clock(trim.upperBound, locale: locale)
                ),
                edit: .window
            )
            adjustable(
                label: string("reminder_sound.trim.start"),
                value: ReminderSoundNames.clock(trim.lowerBound, locale: locale),
                edit: .start
            )
            adjustable(
                label: string("reminder_sound.trim.end"),
                value: ReminderSoundNames.clock(trim.upperBound, locale: locale),
                edit: .end
            )
        }
    }

    private func adjustable(label: String, value: String, edit: SoundTrim.Edit) -> some View {
        Color.clear
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(value)
            .accessibilityAdjustableAction { direction in
                let delta: TimeInterval = switch direction {
                case .increment: Self.step
                case .decrement: -Self.step
                @unknown default: 0
                }
                let proposed: ClosedRange<TimeInterval> = switch edit {
                case .start: (trim.lowerBound + delta)...max(trim.lowerBound + delta, trim.upperBound)
                case .end: trim.lowerBound...max(trim.lowerBound, trim.upperBound + delta)
                case .window: (trim.lowerBound + delta)...(trim.upperBound + delta)
                }
                trim = SoundTrim.clamp(proposed, editing: edit, duration: duration)
            }
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}
