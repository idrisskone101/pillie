//
//  HonestPaywallView.swift
//  Pillie
//

import SwiftUI

struct HonestPaywallView: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    let scene: HonestPaywallScene
    let isPurchasing: Bool
    let onSelect: (PaywallPurchaseIntent) -> Void
    let onPurchase: (PaywallPurchaseIntent) -> Void
    let onRestore: () -> Void
    let onDismiss: () -> Void
    let onContinueFree: (() -> Void)?
    /// The extend offer or the purchase success sheet has taken the plans' place.
    var isSheetAway = false
    var phoneShield: PaywallPhoneShield = .paused

    @State private var isSheetRevealed = false
    @State private var isPhoneRevealed = false
    @State private var storyHeight: CGFloat = 0
    @State private var checkoutHeight: CGFloat = 0
    @State private var topFadeOpacity: CGFloat = 0

    private var sheetOffset: CGFloat {
        isSheetRevealed || accessibilityReduceMotion ? 0 : PaywallEntrance.sheetRise
    }

    private var awayOffset: CGFloat {
        isSheetAway && !accessibilityReduceMotion ? TrialEndExtendSwap.plansDrop : 0
    }

    /// Below the sheet's edge the phone is clipped; once the sheet has gone,
    /// the whole phone shows behind the offer, so the clip lifts too.
    private var heroClipExtra: CGFloat {
        sheetOffset + (isSheetAway ? TrialEndExtendSwap.plansDrop : 0)
    }

    private var phoneOffset: CGFloat {
        isPhoneRevealed || accessibilityReduceMotion ? 0 : PaywallEntrance.phoneRise
    }

    var body: some View {
        GeometryReader { proxy in
            let screenHeight = proxy.size.height + proxy.safeAreaInsets.bottom
            let heroHeight = S3PaywallLayout.heroHeight(
                safeAreaHeight: proxy.size.height,
                screenHeight: screenHeight,
                sheetHeight: storyHeight + checkoutHeight
            )
            ZStack(alignment: .top) {
                backdrop(sheetEdge: proxy.safeAreaInsets.top + heroHeight)

                ScrollView {
                    VStack(spacing: 0) {
                        hero(height: heroHeight)
                        sheet
                    }
                    .frame(minHeight: screenHeight, alignment: .top)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                // The sheet runs to the physical bottom, under the home indicator.
                .ignoresSafeArea(edges: .bottom)

                // The sheet's copy slides under this once it reaches the close
                // row, so it never runs under the status bar or the X.
                topFade(statusBarHeight: proxy.safeAreaInsets.top)
                    .opacity(isSheetAway ? 0 : topFadeOpacity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                // Leaves the tree while away so VoiceOver and axe never reach
                // the dropped buttons behind the extend offer or success sheet.
                if !isSheetAway {
                    checkout
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .ignoresSafeArea(edges: .bottom)
                        .transition(
                            accessibilityReduceMotion
                                ? .opacity
                                : .offset(y: TrialEndExtendSwap.plansDrop)
                        )
                }

                // Pinned outside the scroll so it never rides up into the status
                // bar. Once Plus is on, the success sheet's button is the way out.
                if scene.chrome.showsClose && phoneShield == .paused {
                    closeButton
                        .padding(.top, S3PaywallLayout.phoneTopInset)
                        .padding(.trailing, 16)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .coordinateSpace(.named(S3PaywallLayout.space))
        }
        .animation(
            TrialEndExtendSwap.animation(arriving: !isSheetAway, reduceMotion: accessibilityReduceMotion),
            value: isSheetAway
        )
        .onAppear {
            let reduced = accessibilityReduceMotion
            withAnimation(reduced ? PaywallEntrance.fade : PaywallEntrance.sheet) { isSheetRevealed = true }
            withAnimation(reduced ? PaywallEntrance.fade : PaywallEntrance.phone) { isPhoneRevealed = true }
        }
    }

    private func topFade(statusBarHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            PillieTheme.bg
                .frame(height: statusBarHeight + S3PaywallLayout.closeRowBottom)
            LinearGradient(
                colors: [PillieTheme.bg, PillieTheme.bg.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: S3PaywallLayout.topFadeHeight)
        }
        .ignoresSafeArea(edges: .top)
    }

    // MARK: - Hero

    private func backdrop(sheetEdge: CGFloat) -> some View {
        LinearGradient(
            colors: [S3PaywallLayout.backdropTop, S3PaywallLayout.backdropSheetEdge],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: sheetEdge)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(S3PaywallLayout.backdropSheetEdge)
        .ignoresSafeArea()
    }

    private func hero(height: CGFloat) -> some View {
        PaywallPhoneMockup(shield: phoneShield)
            .offset(y: phoneOffset)
            .animation(accessibilityReduceMotion ? PaywallEntrance.fade : PaywallEntrance.phoneFade) {
                $0.opacity(isPhoneRevealed ? 1 : 0)
            }
            .padding(.top, S3PaywallLayout.phoneTopInset)
            .frame(maxWidth: .infinity)
            // Clip at the sheet's moving top edge so the phone rises from behind it.
            .frame(height: height + heroClipExtra, alignment: .top)
            .clipped()
            .frame(height: height, alignment: .top)
    }

    private var closeButton: some View {
        Button(action: onDismiss) {
            PillieIcon(.x, tone: .ink, size: 16)
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(0.9), in: Circle())
        }
        .accessibilityLabel(PillieLocalization.string(
            "global.action.close",
            locale: locale
        ))
        .accessibilityIdentifier("paywallClose")
        .accessibilitySortPriority(1)
    }

    // MARK: - Sheet

    /// Scrolls under the pinned checkout; its bottom padding keeps the last
    /// line clear of the checkout when the copy runs long.
    private var sheet: some View {
        story
            .padding(.horizontal, 24)
            .padding(.top, S3PaywallLayout.sheetTopPadding)
            .padding(.bottom, checkoutHeight)
            .frame(maxHeight: .infinity, alignment: .top)
            .onGeometryChange(for: CGFloat.self) { geometry in
                S3PaywallLayout.topFadeOpacity(sheetTop: geometry.frame(in: .named(S3PaywallLayout.space)).minY)
            } action: { topFadeOpacity = $0 }
            .background {
                S3PaywallLayout.sheetShape
                    .fill(PillieTheme.bg)
                    .shadow(color: .black.opacity(0.06), radius: 20, y: -4)
            }
            .offset(y: sheetOffset + awayOffset)
            .opacity(isSheetRevealed && !(isSheetAway && accessibilityReduceMotion) ? 1 : 0)
            .allowsHitTesting(!isSheetAway)
            .accessibilityHidden(isSheetAway)
    }

    private var story: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(scene.story.title)
                .font(.pillie(30, weight: .black))
                .pillieTracking(-0.6)
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(scene.story.subtitle)
                .font(.pillie(14, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)

            PaywallPlusIncludes()
                .padding(.top, 20)

            planCards
                .padding(.top, 22)

            review
                .padding(.top, 20)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { storyHeight = $0 }
    }

    /// Pinned to the bottom edge so the purchase button and Restore show at
    /// rest in every locale and text size, whatever the story's length.
    private var checkout: some View {
        VStack(spacing: 0) {
            purchaseButton

            if let onContinueFree {
                Button(action: onContinueFree) {
                    Text(PillieLocalization.string(
                        "trial.end.continue_free",
                        table: "Commerce",
                        locale: locale
                    ))
                    .font(.pillie(14, weight: .semibold))
                    .foregroundStyle(PillieTheme.textMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
            }

            reassurance
                .padding(.top, 10)

            footerLinks
                .padding(.top, 2)
        }
        .padding(.horizontal, 24)
        .padding(.top, S3PaywallLayout.checkoutGap)
        .padding(.bottom, 24)
        .background {
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [PillieTheme.bg.opacity(0), PillieTheme.bg],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: S3PaywallLayout.checkoutGap)
                PillieTheme.bg
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { checkoutHeight = $0 }
        .offset(y: sheetOffset)
        .opacity(isSheetRevealed ? 1 : 0)
    }

    private var planCards: some View {
        HStack(spacing: 8) {
            ForEach(scene.checkout.cards, id: \.intent) { card in
                planCard(card)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func planCard(_ card: PaywallPlanCard) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let secondaryInk = card.isSelected ? PillieTheme.textPrimary : PillieTheme.textMuted
        return Button {
            onSelect(card.intent)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(card.title)
                    .font(.pillie(13, weight: .semibold))
                    .foregroundStyle(secondaryInk)

                Text(card.price)
                    .font(.pillie(20, weight: .black))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.top, 4)

                Text(card.caption)
                    .font(.pillie(11, weight: .medium))
                    .foregroundStyle(secondaryInk)
                    .padding(.top, 2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 92, maxHeight: .infinity, alignment: .topLeading)
            .background(card.isSelected ? PillieTheme.coralLight : Color.white, in: shape)
            .overlay {
                shape.strokeBorder(
                    card.isSelected ? PillieTheme.dark : PillieTheme.hairline,
                    lineWidth: card.isSelected ? 2 : 1
                )
            }
            .overlay(alignment: .top) {
                if let badge = card.savingsBadge {
                    Text(badge)
                        .font(.pillie(10, weight: .extraBold))
                        .pillieTracking(0.4)
                        .textCase(.uppercase)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(PillieTheme.dark, in: Capsule())
                        .offset(y: -10)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.accessibilityLabel)
        .accessibilityAddTraits(card.isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("paywallTile.\(card.intent.pilliePlusPlan.analyticsPlan.rawValue)")
    }

    private var review: some View {
        let story = scene.story
        let open = locale.quotationBeginDelimiter ?? "\u{201C}"
        let close = locale.quotationEndDelimiter ?? "\u{201D}"
        return VStack(spacing: 6) {
            Text(open + story.review.quote + "\u{2060}" + close)
                .font(.pillie(13, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    ForEach(0..<5, id: \.self) { _ in
                        PillieIcon(.starSolid, size: 12)
                    }
                }
                .foregroundStyle(S3PaywallLayout.starInk)
                .accessibilityHidden(true)

                Text(story.review.source)
                    .font(.pillie(11, weight: .medium))
                    .foregroundStyle(PillieTheme.textMuted)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Checkout

    private var purchaseButton: some View {
        Button {
            onPurchase(scene.checkout.selectedIntent)
        } label: {
            Group {
                if isPurchasing {
                    ProgressView()
                        .tint(.white)
                } else {
                    // Large text wraps to a second line before it shrinks,
                    // and never runs into the capsule's rounded ends.
                    Text(scene.checkout.primaryCTA)
                        .font(.pillie(16, weight: .bold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 8)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 56)
            .background(scene.checkout.isPurchaseEnabled ? PillieTheme.dark : PillieTheme.textMuted)
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
        }
        .disabled(!scene.checkout.isPurchaseEnabled || isPurchasing)
        .accessibilityIdentifier("paywallPurchaseButton")
    }

    private var reassurance: some View {
        Text(scene.checkout.reassurance)
            .font(.pillie(12, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            // Restore's touch slop reaches into this line; claiming the
            // tap keeps the reassurance from starting a restore.
            .contentShape(Rectangle())
            .onTapGesture {}
            .accessibilityRespondsToUserInteraction(false)
            .accessibilityIdentifier("paywallReassurance")
    }

    private var footerLinks: some View {
        HStack(spacing: 20) {
            Button(action: onRestore) {
                footerLabel("paywall.footer.restore")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PillieLocalization.string(
                "paywall.action.restore",
                table: "Commerce",
                locale: locale
            ))
            .accessibilityIdentifier("paywallRestoreButton")

            Link(destination: PaywallLegalLinks.terms) {
                footerLabel("paywall.footer.terms")
            }
            .accessibilityIdentifier("paywallTermsLink")

            Link(destination: PaywallLegalLinks.privacy) {
                footerLabel("paywall.footer.privacy")
            }
            .accessibilityIdentifier("paywallPrivacyLink")
        }
        .frame(maxWidth: .infinity)
    }

    private func footerLabel(_ key: String) -> some View {
        Text(PillieLocalization.string(key, table: "Commerce", locale: locale))
            .font(.pillie(12, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

private enum S3PaywallLayout {
    static let space = "s3Paywall"
    static let phoneTopInset: CGFloat = 12
    /// The pinned close button's bottom edge, under the safe area's top, plus a little air.
    static let closeRowBottom: CGFloat = phoneTopInset + 32 + 6
    /// Matches the fade above the pinned checkout.
    static let topFadeHeight: CGFloat = checkoutGap
    static let sheetTopPadding: CGFloat = 26
    /// The least space between the review and the purchase button.
    static let checkoutGap: CGFloat = 24
    /// Cuts the phone just under the shield's mark, clear of its title.
    static let minHeroHeight: CGFloat = 190
    static let backdropTop = Color(hex: "F9DED7")
    static let backdropSheetEdge = Color(hex: "F6E3DD")
    static let starInk = Color(hex: "D8AA88")

    /// The top fade shows once the sheet's top edge (in points under the safe
    /// area's top) rises past the fade, and is solid once it reaches the close row.
    static func topFadeOpacity(sheetTop: CGFloat) -> CGFloat {
        let fadeEnd = closeRowBottom + topFadeHeight
        return min(max((fadeEnd - sheetTop) / topFadeHeight, 0), 1)
    }

    static let sheetShape = UnevenRoundedRectangle(
        topLeadingRadius: 32,
        bottomLeadingRadius: 0,
        bottomTrailingRadius: 0,
        topTrailingRadius: 32,
        style: .continuous
    )

    /// Visible hero, from the safe-area top to the sheet's top edge. When the
    /// story does not fit above the checkout, the hero drops to
    /// `minHeroHeight` rather than a height that would slice the shield's
    /// copy; past that the story scrolls.
    static func heroHeight(safeAreaHeight: CGFloat, screenHeight: CGFloat, sheetHeight: CGFloat) -> CGFloat {
        let preferred = min(max(safeAreaHeight * 0.385, minHeroHeight), 300)
        let fits = screenHeight - sheetTopPadding - sheetHeight >= preferred
        return sheetHeight == 0 || fits ? preferred : minHeroHeight
    }
}

/// Option A ("Rise") from the Paper entrance storyboards on p-G-0.
private enum PaywallEntrance {
    static let sheetRise: CGFloat = 64
    static let phoneRise: CGFloat = 120
    static let sheet = Animation.spring(duration: 0.55, bounce: 0.1)
    static let phone = Animation.spring(duration: 0.6, bounce: 0.15).delay(0.08)
    static let phoneFade = Animation.easeOut(duration: 0.16).delay(0.08)
    static let fade = Animation.easeOut(duration: 0.25)
}
