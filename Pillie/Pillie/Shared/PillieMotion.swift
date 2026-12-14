//
//  PillieMotion.swift
//  Pillie
//

import Foundation
import SwiftUI

enum PillieMotion {
    enum Semantic: CaseIterable, Equatable {
        case quick
        case standard
        case entrance
        case commitSpring
        case rewardSpring
        /// A surface growing to fill the screen.
        case surfaceOpen
        /// The way back, and a pulled sheet or fold settling on release.
        case surfaceClose
        /// The leading edge of a stretching control.
        case pillFront
        /// Its trailing edge.
        case pillBack
        /// A container springing back after it widened.
        case capsuleReturn
        /// A state change nobody caused, such as a pill going late while Home is open.
        case drift
    }

    enum Curve: Equatable {
        case easeInOut
        case timingCurve
        case spring
    }

    struct Profile: Equatable {
        let curve: Curve
        let duration: Double
        let response: Double?
        let dampingFraction: Double?
        let usesCalmerSpatialMotion: Bool

        var animation: Animation {
            switch curve {
            case .easeInOut:
                return .easeInOut(duration: duration)
            case .timingCurve:
                return .timingCurve(0.2, 0.8, 0.2, 1.0, duration: duration)
            case .spring:
                return .spring(
                    response: response ?? duration,
                    dampingFraction: dampingFraction ?? 0.78
                )
            }
        }
    }

    static func profile(
        for semantic: Semantic,
        accessibilityReduceMotion: Bool = false,
        performanceTier: PerformanceTier = .standard
    ) -> Profile {
        if accessibilityReduceMotion || performanceTier == .constrained {
            return calmerProfile(for: semantic)
        }

        switch semantic {
        case .quick:
            return Profile(
                curve: .easeInOut,
                duration: 0.16,
                response: nil,
                dampingFraction: nil,
                usesCalmerSpatialMotion: false
            )
        case .standard:
            return Profile(
                curve: .easeInOut,
                duration: 0.25,
                response: nil,
                dampingFraction: nil,
                usesCalmerSpatialMotion: false
            )
        case .entrance:
            return Profile(
                curve: .timingCurve,
                duration: 0.5,
                response: nil,
                dampingFraction: nil,
                usesCalmerSpatialMotion: false
            )
        case .commitSpring:
            return Profile(
                curve: .spring,
                duration: 0.3,
                response: 0.3,
                dampingFraction: 0.7,
                usesCalmerSpatialMotion: false
            )
        case .rewardSpring:
            return Profile(
                curve: .spring,
                duration: 0.35,
                response: 0.35,
                dampingFraction: 0.6,
                usesCalmerSpatialMotion: false
            )
        case .surfaceOpen:
            return spring(response: 0.5, dampingFraction: 0.86)
        case .surfaceClose:
            return spring(response: 0.42, dampingFraction: 0.9)
        case .pillFront:
            return spring(response: 0.28, dampingFraction: 0.72)
        case .pillBack:
            return spring(response: 0.4, dampingFraction: 0.72)
        case .capsuleReturn:
            return spring(response: 0.45, dampingFraction: 0.5)
        case .drift:
            return Profile(
                curve: .easeInOut,
                duration: 0.4,
                response: nil,
                dampingFraction: nil,
                usesCalmerSpatialMotion: false
            )
        }
    }

    private static func spring(response: Double, dampingFraction: Double) -> Profile {
        Profile(
            curve: .spring,
            duration: response,
            response: response,
            dampingFraction: dampingFraction,
            usesCalmerSpatialMotion: false
        )
    }

    static func animation(
        for semantic: Semantic,
        accessibilityReduceMotion: Bool = false,
        performanceTier: PerformanceTier = .standard
    ) -> Animation {
        profile(
            for: semantic,
            accessibilityReduceMotion: accessibilityReduceMotion,
            performanceTier: performanceTier
        ).animation
    }

    /// Whether purely cosmetic, looping decoration (background blobs, pulse
    /// rings, breathing/float loops) should run. Such motion carries no meaning,
    /// so it is suppressed for Reduce Motion users and on constrained devices.
    /// The single source of truth every onboarding screen should consult rather
    /// than re-deriving the boolean.
    static func decorativeMotionEnabled(
        accessibilityReduceMotion: Bool,
        performanceTier: PerformanceTier = .current
    ) -> Bool {
        !accessibilityReduceMotion && performanceTier == .standard
    }

    private static func calmerProfile(for semantic: Semantic) -> Profile {
        let duration: Double
        switch semantic {
        case .quick:
            duration = 0.12
        case .standard, .commitSpring, .rewardSpring,
             .surfaceOpen, .surfaceClose, .pillFront, .pillBack, .capsuleReturn, .drift:
            duration = 0.16
        case .entrance:
            duration = 0.22
        }

        return Profile(
            curve: .easeInOut,
            duration: duration,
            response: nil,
            dampingFraction: nil,
            usesCalmerSpatialMotion: true
        )
    }
}
