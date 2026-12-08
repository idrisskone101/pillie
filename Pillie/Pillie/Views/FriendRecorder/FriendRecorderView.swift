//
//  FriendRecorderView.swift
//  Pillie
//

import os
import SwiftUI
import UIKit

/// Where recorder mode opens.
enum FriendRecorderStart: Hashable, Identifiable {
    case intro
    #if DEBUG
    /// `pillie://debug/friend-recorder?preset=<name>`: "Pick the best part"
    /// on a bundled sound, since a simulator has no microphone.
    case preset(PresetSound)
    #endif

    var id: Self { self }
}

/// Recorder mode: a friend records a reminder sound for someone who uses
/// Pillie and sends it back as an `.m4a` through the share sheet. It sits
/// above everything, asks for nothing but the microphone, and keeps nothing:
/// every file it made is deleted when the share sheet closes or the friend
/// leaves. Reached from `pillie://record`, the first onboarding screen, and
/// the PillieClip App Clip, where it is the whole app.
struct FriendRecorderView: View {
    enum Step: Equatable {
        case intro
        case recording
        case trimming(SoundDraft)
        case sharing(SoundDraft, file: URL)
        case done
    }

    let start: FriendRecorderStart
    /// Nil in the App Clip, where there is nothing to go back to: no Close
    /// on the intro or the done screen.
    let onClose: (() -> Void)?

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    @State private var step: Step = .intro
    @State private var player = ReminderSoundPreviewPlayer()

    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    var body: some View {
        ZStack {
            switch step {
            case .intro:
                intro
                    .transition(.opacity)
            case .recording:
                ReminderSoundRecordScreen(
                    shown: true,
                    onBack: { go(to: .intro) },
                    onRecorded: { go(to: .trimming($0)) },
                    promptKey: "reminder_sound.recorder.prompt"
                )
                .transition(.opacity)
            case .trimming(let draft), .sharing(let draft, _):
                ReminderSoundTrimScreen(
                    initial: draft,
                    shown: true,
                    player: player,
                    saveTitleKey: "reminder_sound.recorder.send",
                    onBack: {
                        SoundImport.discard(draft)
                        go(to: .recording)
                    },
                    onSave: share
                )
                .transition(.opacity)
            case .done:
                done
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PillieTheme.cardWhite.ignoresSafeArea())
        .overlay(alignment: .top) { sharingMarker }
        .environment(\.reminderSoundShowsGrabber, false)
        .sheet(isPresented: isSharing) {
            if case .sharing(_, let file) = step {
                FriendRecorderShareSheet(file: file, onFinish: finishSharing)
                    .presentationDetents([.medium])
                    .ignoresSafeArea()
            }
        }
        .task { await open(start) }
        .onDisappear(perform: discardFiles)
    }

    // MARK: - Screens

    private var intro: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer(minLength: 0)
                if onClose != nil {
                    SettingsGlassButton(kind: .close, action: close)
                }
            }
            .frame(height: 40)
            .padding(.top, 8)
            Spacer(minLength: 24)
            Image(systemName: "mic.fill")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
                .frame(width: 88, height: 88)
                .background(PillieTheme.coral, in: Circle())
                .accessibilityHidden(true)
                .padding(.bottom, 28)
            Text(string("reminder_sound.recorder.intro.title"))
                .font(.pillieExtraBold(34))
                .pillieTracking(-0.68)
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("friendRecorderIntro")
                .padding(.bottom, 10)
            Text(string("reminder_sound.recorder.intro.subtitle"))
                .font(.pillie(17))
                .foregroundStyle(PillieTheme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 24)
            Button(string("reminder_sound.recorder.intro.start")) { go(to: .recording) }
                .buttonStyle(.pillieDark)
                .accessibilityIdentifier("friendRecorderStart")
                .padding(.bottom, 16)
        }
        .padding(.horizontal, PillieTheme.screenHorizontalPadding)
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 24)
            Text(string("reminder_sound.recorder.done.title"))
                .font(.pillieExtraBold(34))
                .pillieTracking(-0.68)
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("friendRecorderDone")
            Spacer(minLength: 24)
            VStack(spacing: 12) {
                Button(string("reminder_sound.recorder.done.again")) { go(to: .recording) }
                    .buttonStyle(.pillieDark)
                    .accessibilityIdentifier("friendRecorderAgain")
                if onClose != nil {
                    Button(action: close) {
                        Text(string("reminder_sound.recorder.done.close"))
                            .font(.pillieBodyBold())
                            .foregroundStyle(PillieTheme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(SettingsPressStyle())
                    .accessibilityIdentifier("friendRecorderClose")
                }
            }
            .padding(.bottom, 16)
        }
        .padding(.horizontal, PillieTheme.screenHorizontalPadding)
    }

    /// The system share sheet is a remote view with nothing a flow can read,
    /// so the cover names the file it is sharing while the sheet is up.
    @ViewBuilder private var sharingMarker: some View {
        if case .sharing(_, let file) = step {
            Color.clear
                .frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityLabel(file.lastPathComponent)
                .accessibilityIdentifier("friendRecorderSharing")
        }
    }

    // MARK: - Steps

    private var isSharing: Binding<Bool> {
        Binding(
            get: {
                if case .sharing = step { return true }
                return false
            },
            set: { if !$0 { finishSharing() } }
        )
    }

    private func go(to next: Step) {
        withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
            step = next
        }
    }

    /// "Send it back": the trim screen has rendered the take; it becomes an
    /// `.m4a` named after the sound, and the share sheet opens on it.
    private func share(_ draft: SoundDraft, _ rendered: RenderedSound) async throws {
        let name = CustomSound.resolvedName(draft.name, fallback: string(draft.source.defaultNameKey))
        let file = try await SoundShareFile.export(
            rendered,
            baseName: SoundFileName.shareBaseName(for: name, fallback: string("reminder_sound.recorder.file_name"))
        )
        remove(rendered.url)
        step = .sharing(draft, file: file)
    }

    /// The share sheet closed, sent or not: nothing is kept.
    private func finishSharing() {
        guard case .sharing(let draft, let file) = step else { return }
        SoundShareFile.discard(file)
        SoundImport.discard(draft)
        go(to: .done)
    }

    private func close() {
        discardFiles()
        onClose?()
    }

    private func discardFiles() {
        player.stop()
        switch step {
        case .trimming(let draft):
            SoundImport.discard(draft)
        case .sharing(let draft, let file):
            SoundShareFile.discard(file)
            SoundImport.discard(draft)
        case .intro, .recording, .done:
            break
        }
    }

    private func open(_ start: FriendRecorderStart) async {
        switch start {
        case .intro:
            return
        #if DEBUG
        case .preset(let preset):
            guard let url = Bundle.main.url(forResource: preset.rawValue, withExtension: "caf") else { return }
            do {
                step = .trimming(try await SoundImport.prepare(url, source: .record))
            } catch {
                Self.logger.error("Pillie debug friend recorder failed: \(error.localizedDescription, privacy: .public)")
            }
        #endif
        }
    }

    private func remove(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            Self.logger.error("Pillie friend recorder kept a rendered file: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}

/// The system share sheet on one file. It calls `onFinish` once it closes,
/// whether the file went anywhere or not.
private struct FriendRecorderShareSheet: UIViewControllerRepresentable {
    let file: URL
    let onFinish: () -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, _ in onFinish() }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

extension Notification.Name {
    /// The first onboarding screen's "Recording a sound for a friend?" link.
    static let pillieOpenFriendRecorder = Notification.Name("pillieOpenFriendRecorder")
}
