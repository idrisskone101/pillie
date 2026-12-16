//
//  TabCapsuleLayout.swift
//  Pillie
//

import CoreGraphics

/// Geometry of the floating tab capsule, from the Paper board
/// "A2 · Tab capsule · liquid glass". The finish is close to the flat one from before that board,
/// as on the Settings screen of "A2 · Type fallback · non-Latin languages", over a little glass.
/// Frames are in the capsule's own space.
struct TabCapsuleLayout: Equatable {
    static let tabSize = CGSize(width: 60, height: 48)
    static let tabGap: CGFloat = 6
    static let padding: CGFloat = 6
    /// The glass board's rim. No line is drawn now, but it is still part of the capsule's size.
    static let rim: CGFloat = 1
    static let iconSize: CGFloat = 25
    /// Clear space the bar keeps above the capsule and under it, down to the screen edge.
    static let topInset: CGFloat = 6
    static let bottomInset: CGFloat = 27

    var tabCount: Int
    /// SwiftUI mirrors the tab buttons in right-to-left languages. The UIKit
    /// capsule does not, so slots are counted from the trailing edge here.
    var isRightToLeft: Bool

    var capsuleSize: CGSize {
        let count = CGFloat(tabCount)
        let inset = (Self.padding + Self.rim) * 2
        return CGSize(
            width: count * Self.tabSize.width + (count - 1) * Self.tabGap + inset,
            height: Self.tabSize.height + inset
        )
    }

    static var capsuleHeight: CGFloat {
        tabSize.height + (padding + rim) * 2
    }

    static var barHeight: CGFloat {
        topInset + capsuleHeight + bottomInset
    }

    func slot(for index: Int) -> Int {
        isRightToLeft ? tabCount - 1 - index : index
    }

    func tabFrame(at index: Int) -> CGRect {
        let origin = Self.padding + Self.rim
        return CGRect(
            x: origin + CGFloat(slot(for: index)) * (Self.tabSize.width + Self.tabGap),
            y: origin,
            width: Self.tabSize.width,
            height: Self.tabSize.height
        )
    }

    /// The tab whose slot is nearest `x`, in the capsule's space.
    func nearestTab(toX x: CGFloat) -> Int {
        (0..<tabCount).min { abs(tabFrame(at: $0).midX - x) < abs(tabFrame(at: $1).midX - x) } ?? 0
    }

    /// Where a held pill may sit: no further out than the first and last slots.
    func pillCenter(under x: CGFloat) -> CGFloat {
        let ends = [tabFrame(at: 0).midX, tabFrame(at: tabCount - 1).midX]
        return min(max(x, ends.min() ?? x), ends.max() ?? x)
    }

    /// How far the capsule widens while the pill crosses `steps` tabs.
    static func breath(steps: Int) -> CGFloat {
        switch steps {
        case ...0: 0
        case 1: 8
        default: 12
        }
    }
}
