import Foundation
import Testing

@testable import Pillie

/// What a move of the shears does to a pot: cut it at the soil, trim above its base, or nothing.
/// Value types only, so `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenShearsTests {
    /// A pot 40 points wide whose soil is at (100, 200), drawn at one scene point a rig unit: the
    /// base of the plant runs from 24 above the soil (y 176) to 8 below it (y 208).
    private static func stroke(_ a: CGPoint, _ b: CGPoint, sweeps: Bool = true) -> GardenShears.Stroke? {
        GardenShears.stroke(from: a, to: b, sweeps: sweeps, soil: CGPoint(x: 100, y: 200), plantScale: 1, potWidth: 40)
    }

    @Test("A sideways sweep through the base of the plant cuts at the soil, either way")
    func sidewaysThroughTheBase() {
        #expect(Self.stroke(CGPoint(x: 80, y: 195), CGPoint(x: 120, y: 191)) == .atSoil)
        #expect(Self.stroke(CGPoint(x: 130, y: 203), CGPoint(x: 90, y: 207)) == .atSoil)
        #expect(Self.stroke(CGPoint(x: 70, y: 188), CGPoint(x: 130, y: 188)) == .atSoil)
    }

    @Test("The base reaches 24 rig units up the stem, above the old 12")
    func highInTheBase() {
        #expect(Self.stroke(CGPoint(x: 80, y: 180), CGPoint(x: 120, y: 180)) == .atSoil)
        #expect(Self.stroke(CGPoint(x: 80, y: 177), CGPoint(x: 120, y: 177)) == .atSoil)
        #expect(Self.stroke(CGPoint(x: 80, y: 175), CGPoint(x: 120, y: 175)) == .trims(from: CGPoint(x: 80, y: 175), to: CGPoint(x: 120, y: 175)))
    }

    @Test("Lifting the shears straight up through the pot trims only above the base")
    func verticalLift() {
        #expect(Self.stroke(CGPoint(x: 100, y: 260), CGPoint(x: 100, y: 150)) == .trims(from: CGPoint(x: 100, y: 176), to: CGPoint(x: 100, y: 150)))
        #expect(Self.stroke(CGPoint(x: 90, y: 215), CGPoint(x: 110, y: 185)) == nil)
        #expect(Self.stroke(CGPoint(x: 100, y: 200), CGPoint(x: 100, y: 200)) == nil)
    }

    @Test("A move through the base that is not a sweep cuts nothing there, so it leaves no stump")
    func noStump() {
        #expect(Self.stroke(CGPoint(x: 80, y: 190), CGPoint(x: 120, y: 190), sweeps: false) == nil)
        #expect(Self.stroke(CGPoint(x: 100, y: 190), CGPoint(x: 100, y: 160), sweeps: false) == .trims(from: CGPoint(x: 100, y: 176), to: CGPoint(x: 100, y: 160)))
        #expect(Self.stroke(CGPoint(x: 100, y: 160), CGPoint(x: 100, y: 190), sweeps: false) == .trims(from: CGPoint(x: 100, y: 160), to: CGPoint(x: 100, y: 176)))
    }

    @Test("A sideways sweep higher up the stem trims, and one deep in the pot does nothing")
    func outsideTheBase() {
        #expect(Self.stroke(CGPoint(x: 80, y: 170), CGPoint(x: 120, y: 170)) == .trims(from: CGPoint(x: 80, y: 170), to: CGPoint(x: 120, y: 170)))
        #expect(Self.stroke(CGPoint(x: 80, y: 209), CGPoint(x: 120, y: 209)) == nil)
    }

    private static func shears(along path: [CGPoint]) -> GardenShears {
        var shears = GardenShears(blade: path[0], leash: 24)
        for point in path.dropFirst() { shears.move(to: point) }
        return shears
    }

    @Test("A sweep is a leash of travel more sideways than up or down, however slow")
    func sweep() {
        let slow = (0...30).map { CGPoint(x: 100 + CGFloat($0), y: 200) }
        #expect(Self.shears(along: slow).isSweeping)
        #expect(Self.shears(along: [CGPoint(x: 100, y: 200), CGPoint(x: 60, y: 210)]).isSweeping)
        #expect(Self.shears(along: [CGPoint(x: 100, y: 200), CGPoint(x: 140, y: 170)]).isSweeping)
    }

    @Test("A lift with a sideways wobble, a short nudge and a steep carry are not sweeps")
    func notSweeps() {
        let wobblyLift = (0...40).map { CGPoint(x: 100 + CGFloat($0 % 2) * 3, y: 300 - CGFloat($0) * 2) }
        #expect(!Self.shears(along: wobblyLift).isSweeping)
        #expect(!Self.shears(along: wobblyLift + [CGPoint(x: 106, y: 220)]).isSweeping)
        #expect(!Self.shears(along: [CGPoint(x: 100, y: 200), CGPoint(x: 115, y: 200)]).isSweeping)
        #expect(!Self.shears(along: [CGPoint(x: 100, y: 200), CGPoint(x: 130, y: 160)]).isSweeping)
    }

    @Test("After a lift, a sweep needs a leash of flat travel before it counts")
    func liftThenSweep() {
        let lift = (0...20).map { CGPoint(x: 100, y: 300 - CGFloat($0) * 5) }
        #expect(!Self.shears(along: lift + [CGPoint(x: 110, y: 200)]).isSweeping)
        #expect(Self.shears(along: lift + [CGPoint(x: 115, y: 200), CGPoint(x: 130, y: 200), CGPoint(x: 145, y: 200)]).isSweeping)
    }

    /// Every move of the shears along `path`, as the scene judges it against the pot at (101, 200).
    private static func strokes(along path: [CGPoint]) -> [GardenShears.Stroke?] {
        var shears = GardenShears(blade: path[0], leash: 24)
        return path.dropFirst().map { point in
            let from = shears.blade
            shears.move(to: point)
            return GardenShears.stroke(from: from, to: point, sweeps: shears.isSweeping, soil: CGPoint(x: 101, y: 200), plantScale: 1, potWidth: 40)
        }
    }

    @Test("A slow wobbly lift up through the base never cuts at the soil, and a sweep across it does")
    func wobblyLiftThroughTheBase() {
        let wobblyLift = (0...80).map { CGPoint(x: 100 + CGFloat($0 % 2) * 3, y: 300 - CGFloat($0) * 2) }
        #expect(!Self.strokes(along: wobblyLift).contains(.atSoil))
        let sweep = (0...16).map { CGPoint(x: 60 + CGFloat($0) * 5, y: 190) }
        #expect(Self.strokes(along: sweep).contains(.atSoil))
    }

    @Test("A swipe beside the pot that stops short of the soil point does not cut at the soil")
    func besideThePot() {
        #expect(Self.stroke(CGPoint(x: 140, y: 200), CGPoint(x: 180, y: 200)) == nil)
        #expect(Self.stroke(CGPoint(x: 60, y: 200), CGPoint(x: 99, y: 200)) == nil)
    }

    @Test("On the wall the base follows the plant's scale")
    func wallScale() {
        let soil = CGPoint(x: 100, y: 200)
        let from = CGPoint(x: 80, y: 190), to = CGPoint(x: 120, y: 190)
        #expect(GardenShears.stroke(from: from, to: to, sweeps: true, soil: soil, plantScale: 0.5, potWidth: 40) == .atSoil)
        #expect(GardenShears.stroke(from: from, to: to, sweeps: true, soil: soil, plantScale: 0.25, potWidth: 40) == .trims(from: from, to: to))
    }

    @Test("The cut line crosses the middle of the base, a little over half the pot wide")
    func cutLine() {
        let close = GardenShears.cutLine(soil: CGPoint(x: 100, y: 200), plantScale: 1, potWidth: 40)
        #expect(close.from == CGPoint(x: 76, y: 188))
        #expect(close.to == CGPoint(x: 124, y: 188))
        let wall = GardenShears.cutLine(soil: CGPoint(x: 100, y: 200), plantScale: 0.25, potWidth: 40)
        #expect(wall.from == CGPoint(x: 76, y: 197))
    }
}
