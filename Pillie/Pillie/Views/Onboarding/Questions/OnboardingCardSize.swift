//
//  OnboardingCardSize.swift
//  Pillie
//
//  How tall an onboarding answer card may grow, as a share of the question
//  area, so a taller phone gets a taller card instead of the same fixed cap.
//

import CoreGraphics

/// How tall one answer card may grow, as a share of the question area.
enum OnboardingCardSize: Equatable {
    /// Pick several: checkbox rows.
    case compact
    /// Title only.
    case plain
    /// Title and subtitle.
    case detailed
    /// Icon tile, title, subtitle.
    case illustrated

    init<ID>(question: OnboardingQuestion<ID>) {
        if question.answering != .tapAndGo {
            self = .compact
        } else if question.choices.contains(where: { $0.icon != nil }) {
            self = .illustrated
        } else if question.choices.contains(where: { $0.subtitle != nil }) {
            self = .detailed
        } else {
            self = .plain
        }
    }

    func maxHeight(in availableHeight: CGFloat) -> CGFloat {
        switch self {
        case .compact: return 56
        case .plain: return scaled(availableHeight, share: 0.095, range: 58...72)
        case .detailed: return scaled(availableHeight, share: 0.115, range: 72...88)
        case .illustrated: return scaled(availableHeight, share: 0.155, range: 92...120)
        }
    }

    /// The tile side that leaves 12pt of vertical padding above and below it,
    /// so the tile plus that padding equals the card's own max height.
    func iconTileSide(in availableHeight: CGFloat) -> CGFloat {
        maxHeight(in: availableHeight) - 24
    }

    private func scaled(_ availableHeight: CGFloat, share: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        min(max(availableHeight * share, range.lowerBound), range.upperBound)
    }
}
