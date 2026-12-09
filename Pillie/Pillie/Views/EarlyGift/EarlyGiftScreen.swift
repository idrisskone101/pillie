//
//  EarlyGiftScreen.swift
//  Pillie
//
//  Lifetime Pillie Plus, gifted to early users (ADR 0008, Paper "Early users
//  get lifetime Pillie Plus, as a gift"). The same skeleton as the old
//  sunset notice: coral wash, tilted tile, handwritten line, ticket, rows.
//

import SwiftUI

struct EarlyGiftScreen: View {
    let content: EarlyGiftContent
    /// Shown once the in-app sheet stands in for the App Store link.
    let typedCodeLine: String?
    let isBusy: Bool
    let onClaim: () -> Void
    let onLater: () -> Void
    let onRestore: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    tileRow
                        .padding(.top, 14)
                        .padding(.bottom, 2)
                    words
                        .padding(.top, 8)
                    ticket
                    rows
                }
                .padding(.horizontal, 24)
                .padding(.top, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .accessibilityIdentifier("earlyGift")

            actions
        }
        .background {
            LinearGradient(
                stops: [
                    .init(color: Color(hex: "FFE4DF"), location: 0),
                    .init(color: PillieTheme.bg, location: 0.34),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    private var tileRow: some View {
        HStack(spacing: 16) {
            Image(systemName: "gift")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(PillieTheme.textPrimary)
                .frame(width: 84, height: 84)
                .background(PillieTheme.coral, in: RoundedRectangle(cornerRadius: 26))
                .rotationEffect(.degrees(-4))
                .accessibilityHidden(true)

            Text(content.handwritten)
                .font(.pillieHandwriting(size: 30, for: content.handwritten))
                .foregroundStyle(PillieTheme.textPrimary)
                .rotationEffect(.degrees(-2))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 240, alignment: .leading)
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(content.title)
                .font(.pillie(29, weight: .extraBold))
                .pillieTracking(-0.58)
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(content.body)
                .font(.pillie(16))
                .lineSpacing(4)
                .foregroundStyle(PillieTheme.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var ticket: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(content.ticketLabel)
                    .font(.pillie(11, weight: .extraBold))
                    .pillieTracking(0.44)
                    .textCase(.uppercase)
                    .foregroundStyle(PillieTheme.textMuted)
                Text(content.ticketName)
                    .font(.pillie(17, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Line()
                .stroke(PillieTheme.hairlineStrong, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                .frame(width: 1.5)
                .padding(.vertical, -6)

            Text(content.ticketBadge)
                .font(.pillie(15, weight: .extraBold))
                .foregroundStyle(PillieTheme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(PillieTheme.coral, in: Capsule())
                .rotationEffect(.degrees(-4))
                .fixedSize()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(PillieTheme.listLine, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("earlyGiftTicket")
    }

    private static let rowFills = [PillieTheme.sage, PillieTheme.lavender, PillieTheme.coralLight]

    private var rows: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(zip(content.rows, Self.rowFills)), id: \.0) { row in
                HStack(spacing: 10) {
                    PillieIcon(.check, tone: .ink, size: 12)
                        .frame(width: 22, height: 22)
                        .background(.white, in: Circle())
                        .accessibilityHidden(true)
                    Text(row.0)
                        .font(.pillie(15, weight: .semibold))
                        .foregroundStyle(PillieTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, 12)
                .padding(.trailing, 18)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(row.1, in: Capsule())
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 6) {
            VStack(spacing: 4) {
                if let typedCodeLine {
                    Text(typedCodeLine)
                        .font(.pillie(14, weight: .semibold))
                        .foregroundStyle(PillieTheme.textPrimary)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("earlyGiftTypedCode")
                }
                Text(content.note)
                    .font(.pillie(14, weight: .medium))
                    .foregroundStyle(PillieTheme.textSoft)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            Button(action: onClaim) {
                Group {
                    if isBusy {
                        ProgressView().tint(.white)
                    } else {
                        Text(content.claimAction)
                    }
                }
                .font(.pillie(17, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(PillieTheme.dark, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isBusy)
            .accessibilityIdentifier("earlyGiftClaim")

            switch content.mode {
            case .offer:
                Button(action: onLater) {
                    Text(content.laterAction)
                        .font(.pillie(16, weight: .semibold))
                        .foregroundStyle(PillieTheme.textPrimary)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("earlyGiftLater")
            case .required:
                Button(action: onRestore) {
                    Text(content.restoreAction)
                        .font(.pillie(14, weight: .semibold))
                        .foregroundStyle(PillieTheme.textMuted)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isBusy)
                .accessibilityIdentifier("earlyGiftRestore")
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 12)
    }
}

/// The ticket's dashed tear line.
private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
    }
}

#Preview {
    EarlyGiftScreen(
        content: .make(mode: .offer),
        typedCodeLine: nil,
        isBusy: false,
        onClaim: {},
        onLater: {},
        onRestore: {}
    )
}
