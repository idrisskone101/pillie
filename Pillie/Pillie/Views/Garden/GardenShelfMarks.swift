import SwiftUI

/// What the wall shows for a shelf just opened: the "New shelf" chip over a shelf the streak
/// opened (board section 16, "The new shelf"), and a cover that keeps a bought shelf hidden until
/// its sheet has gone, so it fades in where the person is looking. A new shelf is always the top
/// one, so a wall that scrolls goes to its top for it. Sits over `GardenSceneView`, in its space.
struct GardenShelfMarks: View {
    let layout: GardenLayout
    /// Counted from 1, like `Garden.newShelf`.
    let newShelf: Int?
    /// The shelf just bought, counted from 1, covered until the sheet has gone.
    let openingShelf: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private static let wallTop = "gardenWallTop"
    /// The board's badge sits 52 board pixels above the soil of the middle pot.
    private static let chipAboveSoil: CGFloat = 52

    var body: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .topLeading) {
                Color.clear
                    .frame(width: 1, height: 1)
                    .id(Self.wallTop)
                if let shelf = shown(openingShelf) {
                    let cover = coverFrame(shelf)
                    PillieTheme.bg
                        .frame(width: cover.width, height: cover.height)
                        .offset(x: cover.minX, y: cover.minY)
                        .transition(.opacity)
                }
                if let shelf = shown(newShelf) {
                    chip
                        .frame(width: layout.width)
                        .offset(y: layout.soilPoint(shelf * Garden.potsPerShelf + 2).y - Self.chipAboveSoil * layout.unit)
                }
            }
            .frame(width: layout.width, height: layout.height, alignment: .topLeading)
            .onChange(of: layout.shelves) {
                guard openingShelf != nil, layout.scrolls else { return }
                withAnimation(reduceMotion ? nil : PillieMotion.animation(for: .surfaceOpen)) {
                    proxy.scrollTo(Self.wallTop, anchor: .top)
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// The shelf's index from the bottom, once the layout has it.
    private func shown(_ shelf: Int?) -> Int? {
        guard let shelf, shelf - 1 < layout.shelves else { return nil }
        return shelf - 1
    }

    /// The shelf's row and the board's shadow below it.
    private func coverFrame(_ shelf: Int) -> CGRect {
        let box = layout.sceneBox(shelf: shelf)
        let top = layout.rowTop(shelf)
        return CGRect(x: box.minX, y: top, width: box.width, height: layout.rowHeight + GardenLayout.below * layout.unit)
    }

    private var chip: some View {
        Text(GardenCopy.text("garden.shelf.new", locale: locale))
            .font(.pillie(13, weight: .bold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(PillieTheme.verifiedGreen))
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityIdentifier("gardenNewShelf")
    }
}
