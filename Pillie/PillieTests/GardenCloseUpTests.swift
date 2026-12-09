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

    @Test("A slide let go settles on the nearest pot, and a flick goes one pot on")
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

    @Test("A touch on the pots or the board slides the shelf, one above the soil is on the plants")
    func slidesFromTheShelf() {
        let closeUp = Self.closeUp
        let soil = closeUp.camera(slide: 0).screen(Self.layout.soilPoint(5)).y
        #expect(closeUp.slides(fromScreenY: soil + 20, slide: 0))
        #expect(!closeUp.slides(fromScreenY: soil - 20, slide: 0))
    }
}
