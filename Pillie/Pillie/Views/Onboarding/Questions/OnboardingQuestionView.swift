//
//  OnboardingQuestionView.swift
//  Pillie
//
//  Draws any `OnboardingQuestion`. Tap and go: one tap fills the card coral,
//  the others step back, and after a short hold the answer moves the flow on.
//  Pick several: checkbox cards and a Continue button.
//

import SwiftUI

struct OnboardingQuestionView<ID: Hashable & RawRepresentable>: View where ID.RawValue == String {
    let question: OnboardingQuestion<ID>
    let progress: ProtectionPlanProgress
    let onBack: () -> Void
    let onSkip: (() -> Void)?
    /// One answer for tap and go, every picked answer for pick several.
    let onAnswer: (Set<ID>) -> Void

    @State private var selection: OnboardingChoiceSelection<ID>
    @State private var appeared = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let feedback = OnboardingInteractionFeedback()
    private let performanceTier = PerformanceTier.current

    init(
        question: OnboardingQuestion<ID>,
        progress: ProtectionPlanProgress,
        picked: Set<ID>,
        onBack: @escaping () -> Void,
        onSkip: (() -> Void)? = nil,
        onAnswer: @escaping (Set<ID>) -> Void
    ) {
        self.question = question
        self.progress = progress
        self.onBack = onBack
        self.onSkip = onSkip
        self.onAnswer = onAnswer
        _selection = State(initialValue: OnboardingChoiceSelection(
            picksSeveral: question.answering != .tapAndGo,
            picked: picked
        ))
    }

    private var continueTitle: String? {
        if case .pickSeveral(let title) = question.answering { return title }
        return nil
    }

    private var animationsEnabled: Bool {
        performanceTier == .standard && !reduceMotion
    }

    var body: some View {
        ProtectionPlanScaffold(
            progress: progress,
            onBack: onBack,
            primaryTitle: continueTitle ?? "",
            isPrimaryEnabled: selection.canContinue,
            showsPrimary: continueTitle != nil,
            onPrimary: { onAnswer(selection.picked) },
            secondaryTitle: question.skipTitle,
            onSecondary: onSkip,
            primaryAboveSecondary: true,
            scrollsContent: false
        ) {
            GeometryReader { geometry in
                let availableHeight = geometry.size.height - Self.topInset - Self.bottomInset
                ScrollView(showsIndicators: false) {
                    OnboardingQuestionColumn(
                        availableHeight: availableHeight,
                        cardMaxHeight: cardSize.maxHeight(in: availableHeight),
                        cardSpacing: picksSeveral ? 6 : 10
                    ) {
                        ProtectionPlanQuestionHeader(title: question.title, subtitle: question.subtitle)
                            .reveal(appeared, offset: revealOffset, animation: reveal(delay: PillieTheme.stagger1))

                        ForEach(question.choices) { choice in
                            card(for: choice, iconTileSide: cardSize.iconTileSide(in: availableHeight))
                                .reveal(appeared, offset: revealOffset, animation: reveal(delay: PillieTheme.stagger2))
                                .layoutValue(key: OnboardingQuestionCardRole.self, value: true)
                        }

                        if let footer = question.footer {
                            Text(footer)
                                .font(.pillie(13, weight: .regular))
                                .foregroundStyle(PillieTheme.textMuted)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity)
                                .reveal(appeared, offset: 0, animation: reveal(delay: PillieTheme.stagger3))
                        }
                    }
                    .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                    .padding(.top, Self.topInset)
                    .padding(.bottom, Self.bottomInset)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .onAppear { appeared = true }
        .task(id: selection.answer) {
            guard let answer = selection.answer else { return }
            guard (try? await Task.sleep(for: Self.answerHold)) != nil else { return }
            onAnswer([answer])
        }
    }

    private static var topInset: CGFloat { 4 }
    private static var bottomInset: CGFloat { 16 }
    private static var answerHold: Duration { .milliseconds(350) }

    private var picksSeveral: Bool { selection.picksSeveral }

    private var cardSize: OnboardingCardSize { OnboardingCardSize(question: question) }

    private func card(for choice: OnboardingChoice<ID>, iconTileSide: CGFloat) -> some View {
        let isPicked = selection.picked.contains(choice.id)
        return Button {
            tap(choice.id)
        } label: {
            OnboardingChoiceCard(
                choice: choice,
                isPicked: isPicked,
                isCompact: picksSeveral,
                iconTileSide: iconTileSide
            )
        }
        .buttonStyle(.plain)
        .opacity(selection.stepsBack(choice.id) ? 0.45 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(choice.subtitle.map { "\(choice.title), \($0)" } ?? choice.title)
        .accessibilityAddTraits(isPicked ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(accessibilityHint(isPicked: isPicked))
        .accessibilityIdentifier(question.cardIdentifier(choice.id))
    }

    private func tap(_ id: ID) {
        #if DEBUG || PILLIE_FRAME_PROBE
        TabSwitchFrameProbe.shared.monitor("select-row", duration: 0.5, settle: 0)
        #endif
        var next = selection
        guard next.tap(id) != .ignored else { return }
        let response = feedback.selectChoice(accessibilityReduceMotion: reduceMotion)
        withAnimation(reduceMotion ? nil : response.motionProfile.animation) {
            selection = next
        }
    }

    private func accessibilityHint(isPicked: Bool) -> String {
        let key = switch (picksSeveral, isPicked) {
        case (true, true): "accessibility.selection.selected_remove"
        case (true, false): "accessibility.selection.select_multiple"
        case (false, true): "accessibility.selection.selected"
        case (false, false): "accessibility.selection.choose"
        }
        return PillieLocalization.string(key)
    }

    private var revealOffset: CGFloat {
        guard animationsEnabled else { return 0 }
        return appeared ? 0 : 14
    }

    private func reveal(delay: Double) -> Animation? {
        animationsEnabled ? PillieTheme.fadeInUpCurve.delay(delay) : .easeOut(duration: 0.25)
    }
}

private extension View {
    func reveal(_ appeared: Bool, offset: CGFloat, animation: Animation?) -> some View {
        opacity(appeared ? 1 : 0)
            .offset(y: offset)
            .animation(animation, value: appeared)
    }
}

/// One answer card. Coral with a dark check once picked; otherwise white with a
/// quiet arrow (tap and go) or an empty checkbox (pick several).
private struct OnboardingChoiceCard<ID: Hashable>: View {
    let choice: OnboardingChoice<ID>
    let isPicked: Bool
    let isCompact: Bool
    let iconTileSide: CGFloat

    private var radius: CGFloat { isCompact ? 20 : 28 }

    var body: some View {
        HStack(spacing: 16) {
            if let icon = choice.icon {
                let tileScale = iconTileSide / 104
                Image(decorative: icon.imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: icon.size * 1.75 * tileScale, height: icon.size * 1.75 * tileScale)
                    .frame(width: iconTileSide, height: iconTileSide)
                    .background(
                        isPicked ? PillieTheme.cardWhite : Color(hex: "F5F5F4"),
                        in: RoundedRectangle(cornerRadius: 24 * tileScale, style: .continuous)
                    )
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(choice.title)
                    .font(.pillie(isCompact ? 18 : 22, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                if let subtitle = choice.subtitle {
                    Text(subtitle)
                        .font(.pillie(15, weight: .regular))
                        .foregroundStyle(isPicked ? PillieTheme.textSoft : PillieTheme.textMuted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            indicator
        }
        .padding(.leading, choice.icon == nil ? (isCompact ? 18 : 22) : 12)
        .padding(.trailing, isCompact ? 16 : 20)
        .padding(.vertical, choice.icon != nil ? 12 : (isCompact ? 11 : 14))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(
            isPicked ? PillieTheme.coral : PillieTheme.cardWhite,
            in: RoundedRectangle(cornerRadius: radius, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(isPicked ? Color.clear : PillieTheme.hairline, lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    @ViewBuilder
    private var indicator: some View {
        if isCompact {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(isPicked ? PillieTheme.dark : PillieTheme.hairlineStrong, lineWidth: 1.5)
                .background(
                    isPicked ? PillieTheme.dark : Color.clear,
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .frame(width: 24, height: 24)
                .overlay {
                    if isPicked { PillieIcon(.check, tone: .white, size: 14) }
                }
        } else if isPicked {
            Circle()
                .fill(PillieTheme.dark)
                .frame(width: 34, height: 34)
                .overlay { PillieIcon(.check, tone: .white, size: 16) }
        } else {
            PillieIcon(.arrowRight, tone: .muted, size: 18)
                .frame(width: 34, height: 34)
        }
    }
}

private struct OnboardingQuestionCardRole: LayoutValueKey {
    static let defaultValue = false
}

/// Header, cards, then an optional footer. The cards share the height left
/// over equally, up to `cardMaxHeight`, and never shrink below their own
/// content. A footer sits at the bottom of the available height. When even
/// natural-height cards do not fit (small phone, large text), the column grows
/// past `availableHeight` and the surrounding scroll view scrolls.
private struct OnboardingQuestionColumn: Layout {
    let availableHeight: CGFloat
    let cardMaxHeight: CGFloat
    let cardSpacing: CGFloat
    private let headerSpacing: CGFloat = 20
    private let footerSpacing: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let frames = frames(width: width, subviews: subviews)
        return CGSize(width: width, height: frames.last.map { $0.maxY } ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        for (subview, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            subview.place(
                at: CGPoint(x: bounds.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(width: bounds.width, height: frame.height)
            )
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        let isCard = subviews.map { $0[OnboardingQuestionCardRole.self] }
        let natural = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        let gaps = subviews.indices.dropFirst().map { index in
            switch (isCard[index - 1], isCard[index]) {
            case (true, true): cardSpacing
            case (false, true): headerSpacing
            default: footerSpacing
            }
        }
        let cardCount = CGFloat(isCard.filter { $0 }.count)
        let fixedHeight = zip(natural, isCard).filter { !$0.1 }.map(\.0).reduce(0, +) + gaps.reduce(0, +)
        let share = cardCount > 0 ? (availableHeight - fixedHeight) / cardCount : 0
        let heights = zip(natural, isCard).map { height, card in
            card ? max(height, min(share, cardMaxHeight)) : height
        }

        var frames: [CGRect] = []
        var y: CGFloat = 0
        for index in subviews.indices {
            if index > 0 { y += gaps[index - 1] }
            let isFooter = index == subviews.count - 1 && !isCard[index] && index > 0
            if isFooter { y = max(y, availableHeight - heights[index]) }
            frames.append(CGRect(x: 0, y: y, width: width, height: heights[index]))
            y += heights[index]
        }
        return frames
    }
}
