import os
import SwiftUI

/// The Home card's garden: one picture of the shelves `Garden.homeShelves` picks, drawn when the
/// garden changes and kept, so Home never runs the plant engine. The board draws these rows the
/// full width of the card (`hsc`, 326 wide), where the wall draws them at 105/112.
struct HomeGardenPicture {
    let subject: Subject
    let image: Image

    /// What a picture is of. A new one is drawn when this changes.
    struct Subject: Equatable {
        let garden: Garden
        let width: CGFloat
        let displayScale: CGFloat

        /// Room above the top shelf for its plants (`hsc`'s padding), in board pixels.
        private static let headroom: CGFloat = 30
        private static let zoom = 1 / GardenLayout.shownScale

        fileprivate var layout: GardenLayout {
            let rowHeight = width / GardenLayout.boardPhoneWidth * GardenLayout.shownScale * GardenLayout.pitch
            let rows = max(garden.shelves, GardenLayout.shelvesInView)
            return GardenLayout(width: width, shelves: garden.shelves, hasLockedShelf: false, viewport: rowHeight * CGFloat(rows))
        }

        /// The part of the wall the picture shows, in the layout's own points.
        fileprivate var window: CGRect {
            let layout = layout
            let shown = garden.homeShelves
            let top = layout.rowTop(shown.upperBound - 1) - Self.headroom * layout.unit
            let bottom = layout.rowTop(shown.lowerBound) + layout.rowHeight + GardenLayout.below * layout.unit
            return CGRect(x: layout.rowX, y: top, width: layout.rowWidth, height: bottom - top)
        }

        var height: CGFloat { window.height * Self.zoom }

        fileprivate func draw(_ scene: GardenScene, in context: inout GraphicsContext) {
            let window = window
            context.scaleBy(x: Self.zoom, y: Self.zoom)
            context.translateBy(x: -window.minX, y: -window.minY)
            for shelf in garden.homeShelves.reversed() {
                GardenSceneView.draw(shelf, of: scene, picture: nil, in: &context)
            }
        }
    }

    @MainActor
    init?(_ subject: Subject) {
        guard subject.width > 0 else { return nil }
        let scene = GardenScene()
        scene.configure(displayScale: subject.displayScale, calmMotion: true)
        scene.adopt(subject.garden, layout: subject.layout, only: subject.garden.homeShelves)
        let renderer = ImageRenderer(
            content: Canvas { context, _ in subject.draw(scene, in: &context) }
                .frame(width: subject.width, height: subject.height)
        )
        renderer.scale = subject.displayScale
        guard let picture = renderer.cgImage else {
            Self.log.error("No picture of the garden for Home, \(subject.width) wide")
            return nil
        }
        self.subject = subject
        image = Image(decorative: picture, scale: subject.displayScale)
    }

    private static let log = Logger(subsystem: "com.idrisskone.pillie", category: "garden")
}
