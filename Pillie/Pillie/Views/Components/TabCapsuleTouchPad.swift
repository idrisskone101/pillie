//
//  TabCapsuleTouchPad.swift
//  Pillie
//

import SwiftUI
import UIKit
import os

/// The capsule's touch surface (feedback F7). A tap selects the tab under the
/// finger. A finger that moves along the bar carries the pill, ticks once for
/// each tab it crosses, and selects the nearest tab when it lifts.
struct TabCapsuleTouch: UIViewRepresentable {
    var capsule: TabCapsuleControl
    var onSelect: (PillieTab, TabSelectionGesture) -> Void

    func makeUIView(context: Context) -> TabCapsuleTouchPad {
        TabCapsuleTouchPad(capsule: capsule, layout: layout(in: context), onSelect: onSelect)
    }

    func updateUIView(_ pad: TabCapsuleTouchPad, context: Context) {
        pad.layout = layout(in: context)
        pad.onSelect = onSelect
    }

    private func layout(in context: Context) -> TabCapsuleLayout {
        TabCapsuleLayout(
            tabCount: PillieTab.shown.count,
            isRightToLeft: context.environment.layoutDirection == .rightToLeft
        )
    }
}

final class TabCapsuleTouchPad: UIView {
    var layout: TabCapsuleLayout
    var onSelect: (PillieTab, TabSelectionGesture) -> Void
    private let capsule: TabCapsuleControl

    private static let log = Logger(subsystem: "com.idrisskone.pillie", category: "haptics")

    init(
        capsule: TabCapsuleControl,
        layout: TabCapsuleLayout,
        onSelect: @escaping (PillieTab, TabSelectionGesture) -> Void
    ) {
        self.capsule = capsule
        self.layout = layout
        self.onSelect = onSelect
        super.init(frame: .zero)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        pan.maximumNumberOfTouches = 1
        addGestureRecognizer(pan)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("TabCapsuleTouchPad is code-only")
    }

    @objc private func tapped(_ tap: UITapGestureRecognizer) {
        guard let tab = tab(at: layout.nearestTab(toX: tap.location(in: self).x)) else { return }
        onSelect(tab, .tap)
    }

    @objc private func panned(_ pan: UIPanGestureRecognizer) {
        let x = pan.location(in: self).x
        switch pan.state {
        case .began:
            tick(capsule.view?.beginHold(at: x))
        case .changed:
            tick(capsule.view?.moveHold(to: x))
        case .ended:
            guard let index = capsule.view?.endHold(velocity: pan.velocity(in: self).x),
                  let tab = tab(at: index) else { return }
            onSelect(tab, .drag)
        case .cancelled, .failed:
            capsule.view?.cancelHold()
        default:
            break
        }
    }

    private func tab(at position: Int) -> PillieTab? {
        let shown = PillieTab.shown
        return shown.indices.contains(position) ? shown[position] : nil
    }

    /// One light tick for each tab the pill crosses.
    private func tick(_ crossed: Int?) {
        guard let crossed else { return }
        InteractionFeedback.live.perform(.tabChange)
        Self.log.debug("tab drag crossed to \(crossed, privacy: .public): selection tick")
    }
}
