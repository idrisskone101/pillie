//
//  LegacySunsetNoticeView.swift
//  Pillie
//
//  The once-only thank-you over Home when a grandfathered install's 7 free
//  days start (ADR 0008, Paper "Early users move to paid: the 7 days").
//

import SwiftUI

struct LegacySunsetNoticeView: View {
    let content: LegacySunsetNoticeContent
    let onSeeOptions: () -> Void
    let onNotNow: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    tileRow
                        .padding(.top, 14)
                        .padding(.bottom, 2)
                    words
                        .padding(.top, 8)
                    rows
                }
                .padding(.horizontal, 24)
                .padding(.top, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .accessibilityIdentifier("legacySunsetNotice")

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
        .interactiveDismissDisabled()
    }

    private var tileRow: some View {
        HStack(spacing: 16) {
            Text(content.tileNumber)
                .font(.pillie(48, weight: .extraBold))
                .pillieTracking(-0.96)
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize()
                .frame(minWidth: 84, minHeight: 84)
                .background(PillieTheme.coral, in: RoundedRectangle(cornerRadius: 26))
                .rotationEffect(.degrees(-4))

            Text(content.handwritten)
                .font(.pillieHandwriting(size: 30, for: content.handwritten))
                .foregroundStyle(PillieTheme.textPrimary)
                .rotationEffect(.degrees(-2))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 240, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(content.title)
                .font(.pillie(29, weight: .extraBold))
                .pillieTracking(-0.58)
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(markdown(content.body))
                .font(.pillie(16))
                .lineSpacing(4)
                .foregroundStyle(PillieTheme.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 8) {
            row(content.freeRow, fill: PillieTheme.sage)
            row(content.thenRow, fill: PillieTheme.lavender)
            if let earlyPriceRow = content.earlyPriceRow {
                row(earlyPriceRow, fill: PillieTheme.coralLight)
            }
        }
    }

    private func row(_ text: String, fill: Color) -> some View {
        Text(text)
            .font(.pillie(15, weight: .semibold))
            .foregroundStyle(PillieTheme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(fill, in: Capsule())
    }

    private var actions: some View {
        VStack(spacing: 6) {
            Text(content.promise)
                .font(.pillie(14, weight: .medium))
                .foregroundStyle(PillieTheme.textSoft)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.bottom, 10)

            Button(action: onSeeOptions) {
                Text(content.primaryAction)
                    .font(.pillie(17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(PillieTheme.dark, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("legacySunsetNoticeSeeOptions")

            Button(action: onNotNow) {
                Text(content.secondaryAction)
                    .font(.pillie(16, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("legacySunsetNoticeNotNow")
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 12)
    }

    private func markdown(_ text: String) -> AttributedString {
        (try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(text)
    }
}

#Preview {
    LegacySunsetNoticeView(
        content: LegacySunsetNoticeContent.make(
            offer: LegacySunsetOffer(sunset: LegacySunset(startedAt: Date()), earlyLifetimePrice: "$34.99"),
            calendar: .current,
            now: Date()
        )!,
        onSeeOptions: {},
        onNotNow: {}
    )
}
