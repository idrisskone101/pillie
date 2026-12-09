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

    private static func shears(along path: [CGPoint]) -> GardenShears {
        var shears = GardenShears(blade: path[0], leash: 24)
        for point in path.dropFirst() { shears.move(to: point) }
        return shears
    }

    @Test("A sweep is a leash of sideways travel, however slow")
    func sweep() {
        let slow = (0...30).map { CGPoint(x: 100 + CGFloat($0), y: 200) }
        #expect(Self.shears(along: slow).isSweeping)
        #expect(Self.shears(along: [CGPoint(x: 100, y: 200), CGPoint(x: 60, y: 210)]).isSweeping)
    }

    @Test("A lift with a sideways wobble, a short nudge and a slanted carry are not sweeps")
    func notSweeps() {
        let wobblyLift = (0...40).map { CGPoint(x: 100 + CGFloat($0 % 2) * 3, y: 300 - CGFloat($0) * 2) }
        #expect(!Self.shears(along: wobblyLift).isSweeping)
        #expect(!Self.shears(along: wobblyLift + [CGPoint(x: 106, y: 220)]).isSweeping)
        #expect(!Self.shears(along: [CGPoint(x: 100, y: 200), CGPoint(x: 115, y: 200)]).isSweeping)
        #expect(!Self.shears(along: [CGPoint(x: 100, y: 200), CGPoint(x: 140, y: 170)]).isSweeping)
    }

    @Test("After a lift, a sweep needs a leash of flat travel before it counts")
    func liftThenSweep() {
        let lift = (0...20).map { CGPoint(x: 100, y: 300 - CGFloat($0) * 5) }
        #expect(!Self.shears(along: lift + [CGPoint(x: 110, y: 200)]).isSweeping)
        #expect(Self.shears(along: lift + [CGPoint(x: 115, y: 200), CGPoint(x: 130, y: 200), CGPoint(x: 145, y: 200)]).isSweeping)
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
