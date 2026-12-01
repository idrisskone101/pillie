//
//  PaywallCoverMotion.swift
//  Pillie
//
//  How the plans leave when the success sheet covers them.
//

import SwiftUI

enum PaywallCoverMotion {
    static let plansDrop: CGFloat = 560

    /// The sheet that leaves drops on an ease-in; the one that arrives rises on
    /// a spring that starts while the other is still falling.
    static func animation(arriving: Bool, reduceMotion: Bool) -> Animation {
        switch (arriving, reduceMotion) {
        case (true, false): .spring(duration: 0.55, bounce: 0.12).delay(0.18)
        case (false, false): .easeIn(duration: 0.22)
        case (true, true): .easeOut(duration: 0.25).delay(0.15)
        case (false, true): .easeOut(duration: 0.15)
        }
    }
}
