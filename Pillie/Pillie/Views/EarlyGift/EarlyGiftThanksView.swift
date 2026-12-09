//
//  EarlyGiftThanksView.swift
//  Pillie
//
//  Right after the gift is claimed: one calm screen, then back to the pack.
//

import SwiftUI

struct EarlyGiftThanksView: View {
    let content: EarlyGiftThanksContent
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    tile
                        .padding(.top, 40)
                        .padding(.bottom, 10)
                    Text(content.handwritten)
                        .font(.pillieHandwriting(size: 28, for: content.handwritten))
                        .foregroundStyle(PillieTheme.textPrimary)
                        .rotationEffect(.degrees(-2))
                    Text(content.title)
                        .font(.pillie(27, weight: .extraBold))
                        .pillieTracking(-0.54)
                        .foregroundStyle(PillieTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(content.body)
                        .font(.pillie(16))
                        .lineSpacing(4)
                        .foregroundStyle(PillieTheme.textSoft)
                    status
                        .padding(.top, 6)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .accessibilityIdentifier("earlyGiftThanks")
            }

            Button(action: onDone) {
                Text(content.action)
                    .font(.pillie(17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(PillieTheme.dark, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("earlyGiftThanksDone")
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .background {
            LinearGradient(
                stops: [
                    .init(color: PillieTheme.sage, location: 0),
                    .init(color: PillieTheme.bg, location: 0.4),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    private var tile: some View {
        PillieIcon(.check, tone: .ink, size: 38)
            .frame(width: 92, height: 92)
            .background(PillieTheme.coral, in: RoundedRectangle(cornerRadius: 28))
            .rotationEffect(.degrees(-4))
            .background { Confetti().frame(width: 260, height: 190) }
            .accessibilityHidden(true)
    }

    private var status: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(PillieTheme.verifiedGreen)
                .frame(width: 7, height: 7)
            Text(content.status)
                .font(.pillie(13, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(PillieTheme.cardWhite, in: Capsule())
        .overlay(Capsule().stroke(PillieTheme.listLine, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// A few still pieces of confetti in the app's colours around the tile.
private struct Confetti: View {
    private struct Piece {
        let x: CGFloat
        let y: CGFloat
        let color: Color
        let isDot: Bool
        let angle: Double
    }

    private let pieces: [Piece] = [
        Piece(x: 0.16, y: 0.12, color: PillieTheme.coral, isDot: false, angle: -28),
        Piece(x: 0.56, y: 0.02, color: PillieTheme.breakLavenderLine, isDot: true, angle: 0),
        Piece(x: 0.78, y: 0.2, color: PillieTheme.verifiedGreen, isDot: true, angle: 0),
        Piece(x: 0.06, y: 0.5, color: PillieTheme.amber, isDot: true, angle: 0),
        Piece(x: 0.92, y: 0.46, color: PillieTheme.coral, isDot: true, angle: 0),
        Piece(x: 0.1, y: 0.76, color: PillieTheme.doneGreen, isDot: false, angle: 18),
        Piece(x: 0.86, y: 0.74, color: PillieTheme.amber, isDot: false, angle: 34),
        Piece(x: 0.2, y: 0.3, color: PillieTheme.breakLavenderLine, isDot: true, angle: 0),
    ]

    var body: some View {
        GeometryReader { proxy in
            ForEach(pieces.indices, id: \.self) { index in
                let piece = pieces[index]
                Group {
                    if piece.isDot {
                        Circle().frame(width: 7, height: 7)
                    } else {
                        Capsule().frame(width: 14, height: 5)
                    }
                }
                .foregroundStyle(piece.color)
                .rotationEffect(.degrees(piece.angle))
                .position(x: proxy.size.width * piece.x, y: proxy.size.height * piece.y)
            }
        }
    }
}

#Preview {
    EarlyGiftThanksView(content: .make(), onDone: {})
}
