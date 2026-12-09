import SwiftUI

/// What the wall shows over its pots while she plants: a ring on each empty pot while she carries
/// a packet, solid under her finger (`.pring`, `ringAt`), the "taken" tip (`.tipb`) and the seeds a
/// planting spent (`badge`).
struct SeedPotTargets: View {
    let marks: SeedPotMarks
    let garden: Garden
    let layout: GardenLayout
    let shelvesInView: Range<Int>

    @Environment(\.locale) private var locale

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if marks.carrying != nil {
                ForEach(emptyPotsInView, id: \.self) { pot in
                    ring(pot, isHot: pot == marks.hotPot)
                }
            }
            if let pot = marks.takenPot {
                SeedPotCallout(top: above(pot, by: 128), wallWidth: layout.width) {
                    Text(GardenCopy.text("garden.pot.taken", locale: locale))
                        .font(.pillie(13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(PillieTheme.textPrimary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityIdentifier("gardenPotTaken")
                }
            }
            if let spent = marks.spent {
                SeedPotCallout(top: above(spent.pot, by: 40), wallWidth: layout.width) {
                    SeedsSpentBadge(price: spent.price)
                }
                .id(spent)
            }
        }
        .frame(width: layout.width, height: layout.height)
        .allowsHitTesting(false)
    }

    private var emptyPotsInView: [Int] {
        let pots = (shelvesInView.lowerBound * Garden.potsPerShelf)..<(shelvesInView.upperBound * Garden.potsPerShelf)
        return pots.filter { garden.plants[$0] == nil }
    }

    /// `boardPixels` above the pot's soil, where the board hangs its tip and badge.
    private func above(_ pot: Int, by boardPixels: CGFloat) -> CGPoint {
        let soil = layout.soilPoint(pot)
        return CGPoint(x: soil.x, y: soil.y - boardPixels * layout.unit)
    }

    private func ring(_ pot: Int, isHot: Bool) -> some View {
        let width = layout.potSize.width
        let diameter = width * 1.3
        let center = layout.soilPoint(pot)
        return Circle()
            .fill(PillieTheme.textPrimary.opacity(isHot ? 0.063 : 0))
            .overlay {
                Circle().strokeBorder(
                    PillieTheme.textPrimary.opacity(isHot ? 1 : 0.6),
                    style: isHot ? StrokeStyle(lineWidth: 2.5) : StrokeStyle(lineWidth: 2, dash: [5, 4])
                )
            }
            .frame(width: diameter, height: diameter)
            .offset(x: center.x - diameter / 2, y: center.y + width * 0.42 - diameter / 2)
            .accessibilityHidden(true)
    }
}

/// The marks the wall shows over its pots, decided by the Garden screen.
struct SeedPotMarks: Equatable {
    struct Spent: Hashable {
        let pot: Int
        let price: Int
    }

    var carrying: PlantKind?
    /// The empty pot under the dragged packet.
    var hotPot: Int?
    var takenPot: Int?
    var spent: Spent?
}

extension GardenLayout {
    /// The pot whose column and shelf hold `point`, on a shelf in view. A pot reaches up past its
    /// rim, where a plant in it stands, so a packet held over the plant still finds the pot.
    func pot(at point: CGPoint, in shelves: Range<Int>) -> Int? {
        let column = (Self.boardPhoneWidth - 2 * Self.margin) / CGFloat(Garden.potsPerShelf) * unit
        let pots = (shelves.lowerBound * Garden.potsPerShelf)..<(shelves.upperBound * Garden.potsPerShelf)
        return pots.first { pot in
            let frame = potFrame(pot)
            let top = frame.minY - rowHeight * 0.45
            return abs(point.x - frame.midX) <= column / 2 && point.y >= top && point.y <= frame.maxY
        }
    }
}

/// A label over a pot, its top centre at `top`, kept inside the wall's width.
private struct SeedPotCallout<Content: View>: View {
    let top: CGPoint
    let wallWidth: CGFloat
    @ViewBuilder let content: Content

    @State private var size = CGSize.zero

    var body: some View {
        content
            .fixedSize()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .offset(x: min(max(top.x - size.width / 2, 4), wallWidth - size.width - 4), y: max(top.y, 0))
    }
}

/// The seeds a planting spent, over its pot for two seconds (`badge`).
private struct SeedsSpentBadge: View {
    let price: Int

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    var body: some View {
        HStack(spacing: 4) {
            Image("GardenSeed")
                .resizable()
                .scaledToFit()
                .frame(height: 13)
            Text(GardenCopy.formatted("garden.seeds.spent", locale: locale, arguments: price))
                .font(.pillie(13, weight: .bold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(PillieTheme.textPrimary, in: Capsule())
        .scaleEffect(isShown || reduceMotion ? 1 : 0.6)
        .opacity(isShown ? 1 : 0)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("gardenSeedsSpent")
        .task {
            withAnimation(PillieMotion.animation(for: .rewardSpring, accessibilityReduceMotion: reduceMotion)) { isShown = true }
            guard (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            withAnimation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion)) { isShown = false }
        }
    }
}
