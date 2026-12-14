//
//  SettingsSheetContainer.swift
//  Pillie
//

import SwiftUI

struct SettingsSheetContainer<Content: View>: View {
    let title: String
    let spacing: CGFloat
    let bottomPadding: CGFloat
    @ViewBuilder let content: Content

    init(
        title: String,
        spacing: CGFloat = 24,
        bottomPadding: CGFloat = 16,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.spacing = spacing
        self.bottomPadding = bottomPadding
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .top) {
            PillieTheme.bg
                .ignoresSafeArea()

            VStack(spacing: spacing) {
                SettingsSheetHeader(title: title)

                content

                if bottomPadding > 0 {
                    PillieTheme.bg.frame(height: bottomPadding)
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PillieTheme.bg.ignoresSafeArea())
    }
}

struct SettingsSheetHeader: View {
    let title: String

    var body: some View {
        VStack(spacing: 24) {
            Capsule()
                .fill(PillieTheme.sage)
                .frame(width: 36, height: 5)
                .padding(.top, 36)

            Text(title)
                .font(.pillieSubtitleBold())
                .foregroundStyle(PillieTheme.textPrimary)
        }
    }
}

/// A Settings editor as a sheet (board, A2 · App blocking, "Opened from the
/// Home card or Plus setup"): a drawn grabber, the title with the clear glass
/// close button on the trailing side, then the content. The sheet is as tall
/// as what it holds.
struct SettingsEditorSheet<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 430

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Capsule()
                    .fill(PillieTheme.hairline)
                    .frame(width: 36, height: 5)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                HStack(spacing: 12) {
                    Text(title)
                        .font(.pillieExtraBold(24))
                        .pillieTracking(-0.24)
                        .foregroundStyle(PillieTheme.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    SettingsGlassButton(kind: .close) { dismiss() }
                }
                .padding(.leading, 4)
                .padding(.top, 6)
                content
            }
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, 28)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(PillieTheme.bg.ignoresSafeArea())
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.hidden)
        .presentationBackground(PillieTheme.bg)
    }
}
