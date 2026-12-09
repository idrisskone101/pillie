import Foundation
import Testing

@testable import Pillie

/// When a move of the shears cuts at the soil. Value types only, so
/// `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenShearsTests {
    /// A pot 40 points wide whose soil is at (100, 200), drawn at one scene point a rig unit:
    /// the band runs from 12 above the soil to 8 below it.
    private static func cuts(_ a: CGPoint, _ b: CGPoint) -> Bool {
        GardenShears.cutsAtSoil(from: a, to: b, soil: CGPoint(x: 100, y: 200), plantScale: 1, potWidth: 40)
    }

    @Test("A sideways swipe through the base of the plant cuts at the soil, either way")
    func sidewaysThroughTheBase() {
        #expect(Self.cuts(CGPoint(x: 80, y: 195), CGPoint(x: 120, y: 191)))
        #expect(Self.cuts(CGPoint(x: 130, y: 203), CGPoint(x: 90, y: 207)))
        #expect(Self.cuts(CGPoint(x: 70, y: 188), CGPoint(x: 130, y: 188)))
    }

    @Test("Lifting the shears straight up through the pot does not")
    func verticalLift() {
        #expect(!Self.cuts(CGPoint(x: 100, y: 260), CGPoint(x: 101, y: 150)))
        #expect(!Self.cuts(CGPoint(x: 90, y: 215), CGPoint(x: 110, y: 185)))
        #expect(!Self.cuts(CGPoint(x: 100, y: 200), CGPoint(x: 100, y: 200)))
    }

    @Test("A sideways swipe higher up the stem, or deep in the pot, does not")
    func outsideTheBand() {
        #expect(!Self.cuts(CGPoint(x: 80, y: 187), CGPoint(x: 120, y: 187)))
        #expect(!Self.cuts(CGPoint(x: 80, y: 209), CGPoint(x: 120, y: 209)))
    }

    @Test("Only a fast, flat stroke is a sweep, so a wobble in a slow lift cuts nothing at the soil")
    func sweep() {
        #expect(GardenShears.isSweep(dx: 400, dy: 60, atLeast: 160))
        #expect(GardenShears.isSweep(dx: -160, dy: 80, atLeast: 160))
        #expect(!GardenShears.isSweep(dx: 40, dy: -300, atLeast: 160))
        #expect(!GardenShears.isSweep(dx: 120, dy: 0, atLeast: 160))
        #expect(!GardenShears.isSweep(dx: 300, dy: -200, atLeast: 160))
    }

    @Test("A swipe beside the pot that stops short of the soil point does not")
    func besideThePot() {
        #expect(!Self.cuts(CGPoint(x: 140, y: 200), CGPoint(x: 180, y: 200)))
        #expect(!Self.cuts(CGPoint(x: 60, y: 200), CGPoint(x: 99, y: 200)))
    }

    @Test("On the wall the band follows the plant's scale")
    func wallScale() {
        let soil = CGPoint(x: 100, y: 200)
        let from = CGPoint(x: 80, y: 196), to = CGPoint(x: 120, y: 196)
        #expect(GardenShears.cutsAtSoil(from: from, to: to, soil: soil, plantScale: 0.5, potWidth: 40))
        #expect(!GardenShears.cutsAtSoil(from: from, to: to, soil: soil, plantScale: 0.25, potWidth: 40))
    }
}
