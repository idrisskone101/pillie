//
//  PaywallCoverMotion.swift
//  Pillie
//
//  How the plans, the extend offer and the success screen trade places.
//

import SwiftUI

enum PaywallCoverMotion {
    /// The layer that leaves fades on an ease-in; the one that arrives fades in
    /// on a spring that starts while the other is still leaving.
    static func animation(arriving: Bool, reduceMotion: Bool) -> Animation {
        switch (arriving, reduceMotion) {
        case (true, false): .spring(duration: 0.55, bounce: 0.12).delay(0.18)
        case (false, false): .easeIn(duration: 0.22)
        case (true, true): .easeOut(duration: 0.25).delay(0.15)
        case (false, true): .easeOut(duration: 0.15)
        }
    }
}
