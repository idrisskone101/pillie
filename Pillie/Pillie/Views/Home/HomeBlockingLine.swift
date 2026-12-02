//
//  HomeBlockingLine.swift
//  Pillie
//

import SwiftUI

/// The line under Home's card. Blocking on: what is paused, counted as in Settings
/// (ENG-254), over "stay paused until you check in". Switched off with apps picked:
/// "App blocking" over "Off". It opens the blocked-apps editor, where the switch is.
struct HomeBlockingLine: View {
    let state: HomeBlockingLineState
    let selection: BlockerSelectionState
    let onTap: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                PillieIcon(state == .off ? .shieldOff : .lock, tone: .coral, size: 22)
                VStack(alignment: .leading, spacing: 0) {
                    if state == .off {
                        Text(PillieLocalization.string("today.protection.status_title", locale: locale))
                            .font(.pillie(15, weight: .semibold))
                            .foregroundStyle(PillieTheme.textPrimary)
                        Text(PillieLocalization.string("global.status.off", locale: locale))
                            .font(.pillie(15))
                            .foregroundStyle(PillieTheme.textMuted)
                    } else if selection.hasSelection {
                        Text(PausedAppsWording.count(selection, locale: locale))
                            .font(.pillie(15, weight: .semibold))
                            .foregroundStyle(PillieTheme.textPrimary)
                        Text(PillieLocalization.string(
                            selection.selectedCount == 1 ? "home.blocking.line.one" : "home.blocking.line.other",
                            locale: locale
                        ))
                        .font(.pillie(15))
                        .foregroundStyle(PillieTheme.textMuted)
                    } else {
                        Text(PillieLocalization.string("onboarding.mechanism.enforce.detail", locale: locale))
                            .font(.pillie(15))
                            .foregroundStyle(PillieTheme.textMuted)
                    }
                }
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                PillieIcon(.chevronRight, tone: .foreground, size: 18)
                    .foregroundStyle(Self.chevron)
            }
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("homeBlockingLine")
    }

    private static let chevron = Color(hex: "A8A29E")
}
