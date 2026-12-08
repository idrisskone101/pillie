//
//  ReminderSoundTrimScreen.swift
//  Pillie
//

import os
import SwiftUI

/// "Pick the best part" (Paper, "Reminder sound", board 5): the waveform with
/// the part to keep, Listen, the four voices, a name, and Save. Listen plays
/// the rendered file, the same one Save keeps, so what you hear is what you get.
struct ReminderSoundTrimScreen: View {
    /// The draft as it arrived. The person's edits live here, in this screen,
    /// so a drag redraws this screen and nothing behind it.
    let initial: SoundDraft
    let shown: Bool
    let player: ReminderSoundPreviewPlayer
    /// "Save sound", or "Send it back" in recorder mode.
    var saveTitleKey = "reminder_sound.trim.save"
    let onBack: () -> Void
    /// Keeps the edited draft's rendered file: the library adds it, recorder
    /// mode shares it. A throw shows the "didn't save" line.
    let onSave: (SoundDraft, RenderedSound) async throws -> Void

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    /// The last render, kept while the trim and the voice stay the same.
    @State private var rendered: (key: RenderKey, sound: RenderedSound)?
    @State private var isRendering = false
    @State private var isSaving = false
    @State private var failed = false
    @State private var trim: ClosedRange<TimeInterval>?
    @State private var effect: SoundEffect?
    /// Nil until the person types, so a suggested name can still be cleared.
    @State private var name: String?
    @FocusState private var nameFocused: Bool

    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    private struct RenderKey: Equatable {
        let trim: ClosedRange<TimeInterval>
        let effect: SoundEffect
    }

    private var draft: SoundDraft {
        var draft = initial
        draft.trim = trim ?? initial.trim
        draft.effect = effect ?? initial.effect
        draft.name = name ?? initial.name
        return draft
    }

    private var key: RenderKey { RenderKey(trim: draft.trim, effect: draft.effect) }

    private var trimBinding: Binding<ClosedRange<TimeInterval>> {
        Binding(get: { trim ?? initial.trim }, set: { trim = $0 })
    }

    private var isListening: Bool {
        guard let rendered, rendered.key == key else { return false }
        return player.playingFile == rendered.sound.url
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ReminderSoundSubHeader(title: string(draft.source.titleKey), onBack: back)
                .reminderSoundEntrance(shown, order: 0)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(string("reminder_sound.trim.title"))
                        .font(.pillieExtraBold(30))
                        .pillieTracking(-0.6)
                        .foregroundStyle(PillieTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, 4)
                        .padding(.top, 10)
                        .padding(.bottom, 2)
                        .reminderSoundEntrance(shown, order: 1)
                    trimCard
                        .reminderSoundEntrance(shown, order: 2)
                    effects
                        .reminderSoundEntrance(shown, order: 3)
                    nameField
                        .reminderSoundEntrance(shown, order: 4)
                    if failed {
                        Text(string("reminder_sound.trim.save_failed"))
                            .font(.pillie(15, weight: .medium))
                            .foregroundStyle(PillieTheme.textPrimary)
                            .padding(.horizontal, 4)
                            .transition(.opacity)
                    }
                }
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            saveButton
                .padding(.bottom, 28)
                .reminderSoundEntrance(shown, order: 5)
        }
        .padding(.horizontal, PillieTheme.screenHorizontalPadding)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: key) {
            player.stop()
            failed = false
        }
        .onDisappear {
            player.stop()
            discardPreview()
        }
    }

    // MARK: - Parts

    private var trimCard: some View {
        VStack(spacing: 12) {
            ReminderSoundTrimWaveform(peaks: initial.peaks, duration: initial.duration, trim: trimBinding)
            HStack {
                Text(PillieLocalization.formatted(
                    "reminder_sound.trim.seconds",
                    locale: locale,
                    arguments: Int64(ReminderSoundNames.wholeSeconds(draft.trim.upperBound - draft.trim.lowerBound))
                ))
                .font(.pillie(18, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .monospacedDigit()
                Spacer(minLength: 8)
                listenButton
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .background(PillieTheme.bg, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var listenButton: some View {
        Button(action: listen) {
            HStack(spacing: 8) {
                if isRendering {
                    ProgressView()
                        .controlSize(.small)
                        .tint(PillieTheme.textPrimary)
                } else {
                    PillieIcon(isListening ? .pause : .play, tone: .ink, size: 14)
                }
                Text(string(isListening ? "reminder_sound.trim.stop" : "reminder_sound.trim.listen"))
                    .font(.pillie(15, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(PillieTheme.cardWhite, in: Capsule())
            .shadow(color: ReminderSoundAddColor.tileShadow, radius: 1, y: 1)
            .contentShape(Capsule())
        }
        .buttonStyle(SettingsPressStyle())
        .disabled(isRendering || isSaving)
        .accessibilityIdentifier("reminderSoundTrimListen")
    }

    private var effects: some View {
        HStack(spacing: 8) {
            ForEach(SoundEffect.allCases, id: \.self) { effect in
                let isSelected = draft.effect == effect
                Button {
                    withAnimation(PillieMotion.animation(for: .commitSpring, accessibilityReduceMotion: accessibilityReduceMotion)) {
                        self.effect = effect
                    }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: Self.symbol(effect))
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(PillieTheme.textPrimary)
                            .frame(height: 18)
                            .accessibilityHidden(true)
                        Text(string(effect.titleKey))
                            .font(.pillie(14, weight: isSelected ? .bold : .medium))
                            .foregroundStyle(PillieTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, minHeight: 76)
                    .background(
                        isSelected ? PillieTheme.coral : PillieTheme.bg,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .modifier(ReminderSoundPop(trigger: draft.effect, isActive: isSelected, from: 0.92, spring: .commitSpring))
                }
                .buttonStyle(SettingsPressStyle())
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("reminderSoundEffect_\(effect.rawValue)")
            }
        }
    }

    private var nameField: some View {
        HStack(spacing: 12) {
            TextField(string(draft.source.defaultNameKey), text: nameBinding)
                .font(.pillie(17, weight: .medium))
                .foregroundStyle(PillieTheme.textPrimary)
                .submitLabel(.done)
                .focused($nameFocused)
                .accessibilityIdentifier("reminderSoundNameField")
            Text(string("reminder_sound.trim.name"))
                .font(.pillie(14))
                .foregroundStyle(PillieTheme.textMuted)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 56)
        .background(PillieTheme.bg, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { nameFocused = true }
    }

    /// Starts on the draft's suggested name; cut to the row's limit as it is typed.
    private var nameBinding: Binding<String> {
        Binding(
            get: { name ?? initial.name },
            set: { name = String($0.prefix(CustomSound.nameLimit)) }
        )
    }

    private var saveButton: some View {
        Button(action: save) {
            ZStack {
                if isSaving {
                    ProgressView().tint(.white)
                } else {
                    Text(string(saveTitleKey))
                        .font(.pillie(18, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(PillieTheme.textPrimary, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(SettingsPressStyle())
        .disabled(isSaving || isRendering)
        .accessibilityIdentifier("reminderSoundSave")
    }

    // MARK: - Actions

    private func listen() {
        if isListening {
            player.stop()
            return
        }
        Task {
            guard let sound = await render() else { return }
            player.playFile(sound.url)
        }
    }

    private func save() {
        nameFocused = false
        player.stop()
        isSaving = true
        Task {
            defer { isSaving = false }
            guard let sound = await render() else { return }
            do {
                try await onSave(draft, sound)
                // The library moved the file; nothing is left to discard.
                rendered = nil
            } catch {
                Self.logger.error("Pillie custom sound not saved: \(error.localizedDescription, privacy: .public)")
                withAnimation(PillieMotion.animation(for: .quick)) { failed = true }
            }
        }
    }

    /// The cached file when the trim and voice are unchanged, else a fresh render.
    private func render() async -> RenderedSound? {
        let key = key
        if let rendered, rendered.key == key { return rendered.sound }
        isRendering = true
        defer { isRendering = false }
        do {
            let sound = try await SoundRender.render(draft)
            discardPreview()
            rendered = (key, sound)
            return sound
        } catch {
            Self.logger.error("Pillie custom sound render failed: \(error.localizedDescription, privacy: .public)")
            withAnimation(PillieMotion.animation(for: .quick)) { failed = true }
            return nil
        }
    }

    private func discardPreview() {
        guard let rendered else { return }
        self.rendered = nil
        do {
            try FileManager.default.removeItem(at: rendered.sound.url)
        } catch {
            Self.logger.error("Pillie custom sound preview not removed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func back() {
        player.stop()
        onBack()
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }

    private static func symbol(_ effect: SoundEffect) -> String {
        switch effect {
        case .normal: "waveform"
        case .chipmunk: "hare.fill"
        case .deep: "tortoise.fill"
        case .echo: "dot.radiowaves.right"
        }
    }
}
