import SwiftUI

/// A seed packet with its plant standing up out of it: in the tray while she carries it
/// (`.tool.seeds.picked .spk`), and under her finger while she drags it to a pot.
struct SeedPacket: View {
    let kind: PlantKind
    /// The packet's width. The plant is sized from it.
    let width: CGFloat
    /// How far above the packet's foot the plant stands, as a share of the packet's width.
    var lift: CGFloat = 34.0 / 40

    var body: some View {
        ZStack(alignment: .bottom) {
            SeedPicture(kind: kind, box: CGSize(width: width * 46 / 40, height: width * 34 / 40))
                .padding(.bottom, width * lift)
            Image("GardenPacket")
                .resizable()
                .scaledToFit()
                .frame(width: width)
        }
        .accessibilityHidden(true)
    }
}

/// What the tray's Seeds place and hint row show while she plants, and what they can do: open the
/// menu, drag the carried packet, or cancel it (`seedsBtn` with `pick`, `.ahint .hbtn`).
struct GardenTraySeeds<PacketDrag: Gesture> {
    let planting: GardenPlanting
    /// The packet is under her finger, so the tray's one is faded.
    let packetIsLifted: Bool
    let packetDrag: PacketDrag
    let open: () -> Void
    let cancel: () -> Void
}
