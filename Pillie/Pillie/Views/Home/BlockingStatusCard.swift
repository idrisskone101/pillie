//
//  BlockingStatusCard.swift
//  Pillie
//
//  The "App blocking isn't set up" strip in Home's slot (ENG-264) for a
//  Reminder-Only Onboarding Completion. It routes to Screen Time setup
//  (entitled) or to Plus (free), and is hidden once Protection Plan Activation
//  is reached. Copy and routing live in BlockingStatusPresentation /
//  BlockingStatusCardContent (value-type tested).
//

import SwiftUI

struct BlockingStatusCard: View {
    let content: BlockingStatusCardContent
    let onPrimaryAction: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        // The X sits over the row's button so both stay real buttons.
        ZStack(alignment: .trailing) {
            Button(action: onPrimaryAction) {
                HomeStripRow(title: content.title) {
                    HomeStripMark(glyph: .shieldOff, tone: .coral, background: PillieTheme.coralLight)
                } line: {
                    Text(content.ctaTitle)
                        .font(.pillie(13, weight: .semibold))
                        .underline()
                        .foregroundStyle(PillieTheme.textPrimary)
                        .homeStripLineHeight()
                        .fixedSize(horizontal: false, vertical: true)
                } action: {
                    Color.clear.frame(width: 16, height: 16)
                }
                .homeStripSurface()
                .contentShape(RoundedRectangle(cornerRadius: HomeStripStyle.radius))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(content.title)
            .accessibilityHint(content.ctaTitle)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("homeBlockingStatusCardCTA")

            HomeStripCloseButton(action: onDismiss)
                .padding(.trailing, 17)
                .accessibilityIdentifier("homeBlockingStatusCardDismiss")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeBlockingStatusCard")
    }
}

#Preview {
    VStack(spacing: 16) {
        BlockingStatusCard(
            content: BlockingStatusCardContent.make(for: .incompleteEntitled)!,
            onPrimaryAction: {},
            onDismiss: {}
        )
        BlockingStatusCard(
            content: BlockingStatusCardContent.make(for: .incompleteFree)!,
            onPrimaryAction: {},
            onDismiss: {}
        )
    }
    .padding(20)
    .background(PillieTheme.bg)
}
