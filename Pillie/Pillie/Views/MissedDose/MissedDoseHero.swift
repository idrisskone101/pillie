import SwiftUI

/// The drawing at the top of the missed dose page: the real thing it is about, from the same
/// art the app shows elsewhere. The pill from the shake screen on a white disc (two for a
/// stretch), the pack's own blister for a late new pack, and the Home card's patch and ring
/// dishes. Drawn for a 132 pt disc and scaled from there.
struct MissedDoseHero: View {
    let hero: MissedDosePageLabel.Hero
    var size: CGFloat = 132

    var body: some View {
        switch hero {
        case .pills:
            HStack(spacing: -size * 0.2) {
                disc(size * 0.78) { pill($0) }
                disc(size * 0.78) { pill($0) }
            }
        case .pill:
            disc(size) { pill($0) }
        case .pack:
            disc(size) { photo("PackTileActive", $0) }
        case .patch:
            disc(size) { photo("DishPatch", $0) }
        case .ring, .ringOut:
            disc(size) { photo("DishRing", $0) }
        }
    }

    private func disc<Art: View>(_ diameter: CGFloat, @ViewBuilder art: (CGFloat) -> Art) -> some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [.white, Color(hex: "F7F3EE")],
                    center: UnitPoint(x: 0.38, y: 0.32),
                    startRadius: 0,
                    endRadius: diameter * 0.72
                ))
            art(diameter)
            Circle().strokeBorder(PillieTheme.textPrimary.opacity(0.04), lineWidth: 1)
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: MissedDosePageStyle.shadow.opacity(0.18), radius: diameter * 0.09, y: diameter * 0.076)
    }

    /// The shake screen's pill cutout at half the disc. The pill fills 22% of its 768 px
    /// canvas, so the canvas is drawn larger than the disc and its clear edge hangs over.
    private func pill(_ diameter: CGFloat) -> some View {
        Image("ShakeLayerPill")
            .resizable()
            .scaledToFit()
            .frame(width: diameter * 2.27, height: diameter * 2.27)
            .frame(width: diameter, height: diameter)
    }

    /// A photo shot on white fills the disc, as the Home card's dish does.
    private func photo(_ name: String, _ diameter: CGFloat) -> some View {
        Image(name)
            .resizable()
            .scaledToFill()
            .frame(width: diameter, height: diameter)
            .clipShape(Circle())
    }
}
