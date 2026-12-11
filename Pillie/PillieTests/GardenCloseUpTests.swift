import Foundation
import Testing
#if canImport(CoreGraphics)
import CoreGraphics
#endif

@testable import Pillie

/// Stepping closer to a shelf: where the shelf sits up close, where it rests when slid, and the
/// path between the wall and up close. Value types only, so `scripts/garden-rules/run.sh` runs
/// this file on Linux.
struct GardenCloseUpTests {
    /// A 390 pt phone with four shelves, the second from the bottom stepped closer to.
    private static let layout = GardenLayout(width: 390, shelves: 4, hasLockedShelf: false, viewport: 430)
    private static let closeUp = GardenCloseUp(layout: layout, shelf: 1, screen: CGSize(width: 390, height: 800))

    private static func near(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 0.01 }

    @Test("Up close a pot is 101 pt wide and the shelf 2.2 screens long")
    func boardSizes() {
        let closeUp = Self.closeUp
        #expect(Self.near(closeUp.scale, 2.34667))
        #expect(Self.near(Self.layout.potSize.width * closeUp.scale, 101.2))
        #expect(Self.near(closeUp.maxSlide, 468))
    }

    @Test("The shelf rests with a pot in the middle, or at its end for the first and last pot")
    func stops() {
        let stops = (0..<5).map { Self.closeUp.stop(column: $0) }
        for (stop, expected) in zip(stops, [0, 65.92, 234, 402.08, 468]) {
            #expect(Self.near(stop, expected))
        }
        let middle = Self.closeUp.camera(slide: stops[2]).screen(Self.layout.soilPoint(7))
        #expect(Self.near(middle.x, 195))
    }

    @Test("The board's bottom edge rests above the labels, the dots and the tools")
    func floor() {
        let closeUp = Self.closeUp
        #expect(closeUp.floor == 604)
        let bottom = Self.layout.rowTop(1) + Self.layout.rowHeight
        #expect(Self.near(closeUp.camera(slide: 0).screen(CGPoint(x: 0, y: bottom)).y, 604))
        #expect(closeUp.labelCenter(column: 2, slide: 234) == CGPoint(x: 195, y: 623))
    }

    @Test("VoiceOver finds an empty pot up close over its label's place, above the board's edge")
    func emptyPotFrame() {
        let pot = Self.closeUp.potFrame(column: 2, slide: 234)
        #expect(Self.near(pot.midX, 195))
        #expect(Self.near(pot.width, 101.2))
        #expect(Self.near(pot.maxY, 566.52))
    }

    @Test("A tap picks the nearest pot of the shelf")
    func tappedPot() {
        #expect(Self.closeUp.column(atSceneX: 0) == 0)
        #expect(Self.closeUp.column(atSceneX: 200) == 2)
        #expect(Self.closeUp.column(atSceneX: 240) == 3)
        #expect(Self.closeUp.pot(column: 3) == 8)
    }

    @Test("A slide let go settles on the nearest pot, and a flick goes at least one pot on")
    func landing() {
        let closeUp = Self.closeUp
        #expect(closeUp.column(atSlide: 100) == 1)
        #expect(closeUp.landing(fromSlide: 240, velocity: 100) == 2)
        #expect(closeUp.landing(fromSlide: 240, velocity: -800) == 3)
        #expect(closeUp.landing(fromSlide: 240, velocity: 800) == 2)
        #expect(closeUp.landing(fromSlide: 230, velocity: 800) == 1)
        #expect(closeUp.landing(fromSlide: 468, velocity: -800) == 4)
        #expect(closeUp.landing(fromSlide: 0, velocity: 800) == 0)
    }

    @Test("The way in starts as the wall and ends up close")
    func travel() {
        let closeUp = Self.closeUp
        let origin = CGPoint(x: 0, y: 120)
        let start = closeUp.camera(travel: 0, press: 0, slide: 234, column: 2, wallOrigin: origin)
        #expect(start == GardenCamera(scale: 1, offset: origin))
        let end = closeUp.camera(travel: 1, press: 0, slide: 234, column: 2, wallOrigin: origin)
        let near = closeUp.camera(slide: 234)
        #expect(Self.near(end.scale, near.scale))
        #expect(Self.near(end.offset.x, near.offset.x))
        #expect(Self.near(end.offset.y, near.offset.y))
    }

    @Test("A slide only moves the shelf sideways, by as much as it has come forward, so it can be drawn once and moved")
    func slideIsAMove() {
        let origin = CGPoint(x: 0, y: 120)
        for travel in [0, 0.4, 1] as [CGFloat] {
            let resting = Self.closeUp.camera(travel: travel, press: 0.5, slide: 0, column: 2, wallOrigin: origin)
            let slid = Self.closeUp.camera(travel: travel, press: 0.5, slide: 300, column: 2, wallOrigin: origin)
            #expect(Self.near(slid.scale, resting.scale))
            #expect(Self.near(slid.offset.y, resting.offset.y))
            #expect(Self.near(slid.offset.x, resting.offset.x - 300 * travel))
        }
    }

    @Test("A pressed shelf dips 3 percent about the pot under the finger")
    func dip() {
        let origin = CGPoint(x: 0, y: 120)
        let soil = Self.layout.soilPoint(7)
        let pressed = Self.closeUp.camera(travel: 0, press: 1, slide: 234, column: 2, wallOrigin: origin)
        #expect(pressed.scale == 0.97)
        #expect(Self.near(pressed.screen(soil).x, soil.x))
        #expect(Self.near(pressed.screen(soil).y, soil.y + 120))
    }

    @Test("A camera turns a screen point back into the scene point it shows")
    func cameraRoundTrip() {
        let camera = GardenCamera(scale: 2, offset: CGPoint(x: 10, y: -30))
        #expect(camera.screen(CGPoint(x: 5, y: 40)) == CGPoint(x: 20, y: 50))
        #expect(camera.scene(CGPoint(x: 20, y: 50)) == CGPoint(x: 5, y: 40))
    }

    @Test("A hard flick glides on past the next pot, a gentle one goes one pot on")
    func glide() {
        let closeUp = Self.closeUp
        #expect(closeUp.landing(fromSlide: 234, velocity: -1000) == 3)
        #expect(closeUp.landing(fromSlide: 234, velocity: -2500) == 4)
        #expect(closeUp.landing(fromSlide: 234, velocity: 2500) == 0)
    }

    @Test("Past either end the shelf gives less and less under the finger")
    func edges() {
        let closeUp = Self.closeUp
        #expect(closeUp.slide(dragged: 200) == 200)
        #expect(Self.near(closeUp.slide(dragged: -100), -48.20))
        #expect(Self.near(closeUp.slide(dragged: 568), 516.20))
        #expect(closeUp.slide(dragged: -5000) > -390)
    }

    @Test("A let-go shelf starts at the finger's speed, and a flick near a pot lands on it without passing it")
    func settle() {
        let gentle = GardenCloseUp.settle(fingerVelocity: -100, distance: 50)
        #expect(gentle.initialVelocity == 2)
        let flick = GardenCloseUp.settle(fingerVelocity: -3000, distance: 20)
        #expect(Self.near(CGFloat(flick.initialVelocity), 14.96))
        var position = -20.0, speed = flick.initialVelocity * 20, furthest = position
        for _ in 0..<200_000 {
            speed += (-flick.stiffness * position - flick.damping * speed) * 0.00001
            position += speed * 0.00001
            furthest = max(furthest, position)
        }
        #expect(furthest < 0.5)
    }

    @Test("A finger that stopped before it lifted is not a flick")
    func liftSpeed() {
        var moving = GardenFingerSpeed()
        for step in 0...5 { moving.add(CGPoint(x: 100 + 10 * step, y: 600), at: 0.016 * Double(step)) }
        var stopped = moving, paused = moving
        moving.add(CGPoint(x: 150, y: 600), at: 0.08)
        #expect(Self.near(moving.velocity(at: 0.08).dx, 625))
        stopped.add(CGPoint(x: 150, y: 600), at: 0.13)
        #expect(Self.near(stopped.velocity(at: 0.13).dx, 306.12))
        paused.add(CGPoint(x: 150, y: 600), at: 0.58)
        #expect(paused.velocity(at: 0.58) == .zero)
    }
}
