//
//  ReminderSoundFriendScreen.swift
//  Pillie
//

import SwiftUI

/// Ask a friend (Paper, "Reminder sound", board 6): the white screen the tile
/// grows into. It sends a message and the invite page's link through the
/// share sheet. The page gets the friend Pillie, then opens recorder mode.
/// The friend sends the file back, which the person opens in Pillie. Nothing
/// goes through a server.
struct ReminderSoundFriendScreen: View {
    let shown: Bool
    let onBack: () -> Void

    @Environment(\.locale) private var locale

    private static let steps = [
        "reminder_sound.friend.step.send",
        "reminder_sound.friend.step.record",
        "reminder_sound.friend.step.add",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ReminderSoundSubHeader(title: string("reminder_sound.friend.title"), onBack: onBack)
                .reminderSoundEntrance(shown, order: 0)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    heading
                        .reminderSoundEntrance(shown, order: 1)
                    preview
                        .reminderSoundEntrance(shown, order: 2)
                    stepList
                        .reminderSoundEntrance(shown, order: 3)
                    Text(string("reminder_sound.friend.android"))
                        .font(.pillie(14))
                        .foregroundStyle(PillieTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                        .reminderSoundEntrance(shown, order: 4)
                }
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            send
                .padding(.bottom, 28)
                .reminderSoundEntrance(shown, order: 5)
        }
        .padding(.horizontal, PillieTheme.screenHorizontalPadding)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Parts

    private var heading: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(string("reminder_sound.friend.headline"))
                .font(.pillieExtraBold(30))
                .pillieTracking(-0.6)
                .foregroundStyle(PillieTheme.textPrimary)
            Text(string("reminder_sound.friend.subtitle"))
                .font(.pillie(16))
                .foregroundStyle(PillieTheme.textMuted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 4)
        .padding(.top, 10)
        .padding(.bottom, 2)
    }

    /// The message as the friend will see it, with the link at its end.
    private var preview: some View {
        VStack(alignment: .trailing, spacing: 8) {
            Text(previewText)
                .font(.pillie(16))
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    PillieTheme.coral,
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: 22,
                        bottomLeadingRadius: 22,
                        bottomTrailingRadius: 6,
                        topTrailingRadius: 22,
                        style: .continuous
                    )
                )
                .frame(maxWidth: 262, alignment: .trailing)
            Text(string("reminder_sound.friend.store_note"))
                .font(.pillie(13))
                .foregroundStyle(PillieTheme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .background(PillieTheme.bg, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("reminderSoundFriendPreview")
    }

    private var previewText: AttributedString {
        var text = AttributedString(message + " ")
        let url = PillieAppStore.recordInviteURL
        var link = AttributedString((url.host ?? "") + url.path)
        link.font = .pillie(16, weight: .bold)
        link.underlineStyle = .single
        text.append(link)
        return text
    }

    private var stepList: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, key in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text((index + 1).formatted(.number.locale(locale)))
                        .font(.pillie(14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(PillieTheme.textPrimary, in: Circle())
                    Text(string(key))
                        .font(.pillie(16))
                        .foregroundStyle(PillieTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(16)
        .background(PillieTheme.sage, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var send: some View {
        ShareLink(item: PillieAppStore.recordInviteURL, message: Text(message)) {
            HStack(spacing: 10) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 18, weight: .semibold))
                    .accessibilityHidden(true)
                Text(string("reminder_sound.friend.send"))
                    .font(.pillie(18, weight: .bold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(PillieTheme.textPrimary, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(SettingsPressStyle())
        .accessibilityIdentifier("reminderSoundFriendSend")
    }

    private var message: String { string("reminder_sound.friend.message") }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}
