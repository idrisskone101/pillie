//
//  ReminderSoundRecordScreen.swift
//  Pillie
//

import os
import SwiftUI
import UIKit

/// Record (Paper, "Reminder sound", board 4): a big timer out of 0:30, the
/// waveform filling in as the person speaks, and one round button. Stopping,
/// or reaching 30 seconds, prepares the take and hands it to "Pick the best part".
struct ReminderSoundRecordScreen: View {
    let shown: Bool
    let onBack: () -> Void
    let onRecorded: (SoundDraft) -> Void
    /// The line under the waveform before and while recording.
    var promptKey = "reminder_sound.record.prompt"

    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    @State private var recorder = SoundRecorder()
    @State private var isPreparing = false
    @State private var error: SoundImportError?

    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    var body: some View {
        VStack(spacing: 12) {
            ReminderSoundSubHeader(title: string("reminder_sound.record.title"), onBack: back)
                .reminderSoundEntrance(shown, order: 0)
            Group {
                if recorder.state == .denied {
                    denied
                } else {
                    meter
                }
            }
            .frame(maxHeight: .infinity)
            .reminderSoundEntrance(shown, order: 1)
            if recorder.state != .denied {
                control
                    .padding(.bottom, 40)
                    .reminderSoundEntrance(shown, order: 2)
            }
        }
        .padding(.horizontal, PillieTheme.screenHorizontalPadding)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: recorder.state) { _, state in
            guard case .finished(let url) = state else { return }
            prepare(url)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { recorder.stop() }
        }
        .onDisappear {
            if recorder.state == .recording { recorder.cancel() }
        }
    }

    // MARK: - Parts

    private var meter: some View {
        VStack(spacing: 30) {
            VStack(spacing: 4) {
                Text(ReminderSoundNames.clock(recorder.elapsed, locale: locale))
                    .font(.pillie(76, weight: .black))
                    .monospacedDigit()
                    .pillieTracking(-2.28)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .contentTransition(.numericText())
                Text(PillieLocalization.formatted(
                    "reminder_sound.record.of_max",
                    locale: locale,
                    arguments: ReminderSoundNames.clock(SoundTrim.maxLength, locale: locale)
                ))
                .font(.pillie(16))
                .foregroundStyle(PillieTheme.textMuted)
            }
            .accessibilityElement(children: .combine)
            ReminderSoundLiveWaveform(levels: recorder.levels, elapsed: recorder.elapsed)
                .frame(height: 80)
                .accessibilityHidden(true)
            Text(error.map { string($0.messageKey) }
                ?? string(recorder.state == .failed ? "reminder_sound.record.failed" : promptKey))
                .font(.pillie(18))
                .foregroundStyle(PillieTheme.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var control: some View {
        let isRecording = recorder.state == .recording
        return VStack(spacing: 12) {
            Button(action: toggle) {
                ZStack {
                    Circle()
                        .fill(PillieTheme.coral)
                        .frame(width: 84, height: 84)
                        .background(Circle().fill(PillieTheme.coralFaded).padding(-8))
                    if isPreparing {
                        ProgressView().tint(PillieTheme.textPrimary)
                    } else if isRecording {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(PillieTheme.textPrimary)
                            .frame(width: 28, height: 28)
                    } else {
                        Circle()
                            .fill(PillieTheme.textPrimary)
                            .frame(width: 30, height: 30)
                    }
                }
                .frame(width: 100, height: 100)
                .contentShape(Circle())
            }
            .buttonStyle(SettingsPressStyle())
            .disabled(isPreparing)
            .accessibilityLabel(string(isRecording ? "reminder_sound.record.stop" : "reminder_sound.record.start"))
            .accessibilityIdentifier("reminderSoundRecordButton")
            .animation(PillieMotion.animation(for: .commitSpring, accessibilityReduceMotion: accessibilityReduceMotion), value: isRecording)
            Text(string(isPreparing
                ? "reminder_sound.record.preparing"
                : isRecording ? "reminder_sound.record.stop" : "reminder_sound.record.start"))
                .font(.pillie(15, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
                .accessibilityHidden(true)
        }
    }

    private var denied: some View {
        VStack(spacing: 16) {
            Text(string("reminder_sound.record.denied.title"))
                .font(.pillieExtraBold(26))
                .foregroundStyle(PillieTheme.textPrimary)
                .multilineTextAlignment(.center)
            Text(string("reminder_sound.record.denied.body"))
                .font(.pillie(17))
                .foregroundStyle(PillieTheme.textMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(string("reminder_sound.record.denied.open")) {
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                openURL(url)
            }
            .font(.pillie(17, weight: .semibold))
            .foregroundStyle(PillieTheme.textPrimary)
            .padding(.horizontal, 22)
            .frame(minHeight: 48)
            .background(PillieTheme.coral, in: Capsule())
            .accessibilityIdentifier("reminderSoundOpenSettings")
        }
        .padding(.horizontal, 12)
    }

    // MARK: - Actions

    private func toggle() {
        error = nil
        if recorder.state == .recording {
            recorder.stop()
        } else {
            Task { await recorder.start() }
        }
    }

    private func prepare(_ url: URL) {
        isPreparing = true
        Task {
            defer { isPreparing = false }
            do {
                let draft = try await SoundImport.prepare(url, source: .record)
                removeRecording(url)
                onRecorded(draft)
            } catch let failure as SoundImportError {
                removeRecording(url)
                error = failure
            } catch {
                removeRecording(url)
                Self.logger.error("Pillie recording not prepared: \(error.localizedDescription, privacy: .public)")
                self.error = .failed
            }
        }
    }

    private func removeRecording(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            Self.logger.error("Pillie recording not removed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func back() {
        recorder.cancel()
        onBack()
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}

/// The Record screen's waveform: a bar per slice of 30 seconds, drawn as it
/// is reached, and a dot for each slice still to come.
private struct ReminderSoundLiveWaveform: View {
    let levels: [Float]
    let elapsed: TimeInterval

    var body: some View {
        Canvas { context, size in
            let count = levels.count
            guard count > 0 else { return }
            let step = size.width / CGFloat(count)
            let reached = Int(elapsed / SoundTrim.maxLength * Double(count))
            for index in 0..<count {
                let x = step * (CGFloat(index) + 0.5)
                let height: CGFloat = index <= reached && elapsed > 0
                    ? max(4, CGFloat(levels[index]) * size.height)
                    : 2
                let bar = CGRect(x: x - 1.75, y: (size.height - height) / 2, width: 3.5, height: height)
                context.fill(
                    Path(roundedRect: bar, cornerRadius: 1.75),
                    with: .color(index <= reached && elapsed > 0 ? PillieTheme.textPrimary : ReminderSoundWaveColor.idle)
                )
            }
        }
    }
}

/// Back, a small centred title, and room on the right to balance it.
struct ReminderSoundSubHeader: View {
    let title: String
    let onBack: () -> Void

    @Environment(\.reminderSoundShowsGrabber) private var showsGrabber

    var body: some View {
        VStack(spacing: 12) {
            if showsGrabber {
                Capsule()
                    .fill(ReminderSoundWaveColor.idle)
                    .frame(width: 36, height: 5)
                    .accessibilityHidden(true)
            }
            HStack {
                SettingsGlassButton(kind: .back, action: onBack)
                Spacer(minLength: 8)
                Text(title)
                    .font(.pillie(17, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Color.clear.frame(width: 40, height: 40)
            }
            .padding(.top, 8)
        }
    }
}

extension EnvironmentValues {
    /// Off where the Record and trim screens fill the screen instead of a sheet.
    @Entry var reminderSoundShowsGrabber = true
}

enum ReminderSoundWaveColor {
    /// Unreached bars, bars outside the kept part, and the grabber.
    static let idle = Color(hex: "DAD7D1")
}
