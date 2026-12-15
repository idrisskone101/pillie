//
//  PaywallCoverMotion.swift
//  Pillie
//
//  How the plans, the extend offer and the success screen trade places.
//

import SwiftUI

enum PaywallCoverMotion {
    private static let arrivalDelay = 0.18
    private static let arrivalDuration = 0.55
    private static let reducedArrivalDelay = 0.15
    private static let reducedArrivalDuration = 0.25

    /// When the arriving layer has finished fading in.
    static let settled: Duration = .seconds(arrivalDelay + arrivalDuration)
    static let reducedSettled: Duration = .seconds(reducedArrivalDelay + reducedArrivalDuration)

    /// The layer that leaves fades on an ease-in; the one that arrives fades in
    /// on a spring that starts while the other is still leaving.
    static func animation(arriving: Bool, reduceMotion: Bool) -> Animation {
        switch (arriving, reduceMotion) {
        case (true, false): .spring(duration: arrivalDuration, bounce: 0.12).delay(arrivalDelay)
        case (false, false): .easeIn(duration: 0.22)
        case (true, true): .easeOut(duration: reducedArrivalDuration).delay(reducedArrivalDelay)
        case (false, true): .easeOut(duration: 0.15)
        }
    }
}
