//
//  HomeBlockingLine.swift
//  Pillie
//

import SwiftUI

/// The line under Home's card while app blocking is on. It opens the blocked-apps editor.
struct HomeBlockingLine: View {
    let onTap: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                PillieIcon(.lock, tone: .coral, size: 22)
                Text(PillieLocalization.string("onboarding.mechanism.enforce.detail", locale: locale))
                    .font(.pillie(16))
                    .foregroundStyle(PillieTheme.textMuted)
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
