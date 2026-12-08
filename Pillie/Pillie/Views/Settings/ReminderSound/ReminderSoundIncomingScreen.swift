//
//  ReminderSoundIncomingScreen.swift
//  Pillie
//

import SwiftUI

/// A sound file someone sent, opened in Pillie: a spinner while the real
/// import reads it, then Pick the best part. If the file is not a sound Pillie
/// can use, the import's own message and Close.
struct ReminderSoundIncomingScreen: View {
    let state: ReminderSoundIncoming
    let onClose: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Spacer(minLength: 0)
                if case .failed = state {
                    SettingsGlassButton(kind: .close, action: onClose)
                }
            }
            .frame(height: 40)
            .padding(.horizontal, 4)

            switch state {
            case .preparing:
                VStack(spacing: 14) {
                    ProgressView()
                        .tint(PillieTheme.textPrimary)
                    Text(string("reminder_sound.shared.preparing"))
                        .font(.pillie(15, weight: .medium))
                        .foregroundStyle(PillieTheme.textMuted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("reminderSoundSharedPreparing")
            case .failed(let error):
                Text(string("reminder_sound.shared.failed.title"))
                    .font(.pillieExtraBold(28))
                    .pillieTracking(-0.56)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 4)
                Text(string(error.messageKey))
                    .font(.pillie(15, weight: .medium))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .accessibilityIdentifier("reminderSoundImportError")
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, PillieTheme.screenHorizontalPadding)
        .padding(.top, 35)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PillieTheme.bg.ignoresSafeArea())
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}
