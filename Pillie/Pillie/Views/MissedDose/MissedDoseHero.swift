import SwiftUI

/// The drawing at the top of the missed dose page (board 2H): the pill carried up from the
/// pack, two pills for a stretch, the pack for a late new pack, the patch, or the ring. Drawn
/// for a 132 pt disc and scaled from there.
struct MissedDoseHero: View {
    let hero: MissedDosePageLabel.Hero
    var size: CGFloat = 132

    var body: some View {
        switch hero {
        case .pills:
            HStack(spacing: -size * 0.2) {
                disc(size * 0.78) { pillRing($0) }
                disc(size * 0.78) { pillRing($0) }
            }
        default:
            disc(size) { glyph(for: $0) }
        }
    }

    private func disc<Glyph: View>(_ diameter: CGFloat, @ViewBuilder glyph: (CGFloat) -> Glyph) -> some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [.white, Color(hex: "F7F3EE")],
                    center: UnitPoint(x: 0.38, y: 0.32),
                    startRadius: 0,
                    endRadius: diameter * 0.72
                ))
            Circle().strokeBorder(PillieTheme.textPrimary.opacity(0.04), lineWidth: 1)
            glyph(diameter)
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: MissedDosePageStyle.shadow.opacity(0.18), radius: diameter * 0.09, y: diameter * 0.076)
    }

    @ViewBuilder
    private func glyph(for diameter: CGFloat) -> some View {
        let unit = diameter / 72
        switch hero {
        case .pill, .pills:
            pillRing(diameter)
        case .pack:
            MissedDosePackGlyph()
                .stroke(MissedDosePageStyle.pillCoral, lineWidth: 3 * unit)
                .overlay { MissedDosePackDots().fill(MissedDosePageStyle.pillCoral) }
                .frame(width: 34 * unit, height: 34 * unit)
        case .patch:
            RoundedRectangle(cornerRadius: 9 * unit, style: .continuous)
                .strokeBorder(PillieTheme.patchChangeRose, lineWidth: 4 * unit)
                .frame(width: 32 * unit, height: 32 * unit)
                .rotationEffect(.degrees(12))
        case .ringOut:
            Circle()
                .strokeBorder(PillieTheme.ringReinsertCoral, style: StrokeStyle(lineWidth: 3 * unit, dash: [4 * unit, 3 * unit]))
                .frame(width: 38 * unit, height: 38 * unit)
        case .ring:
            Circle()
                .strokeBorder(PillieTheme.ringReinsertCoral, lineWidth: 3 * unit)
                .frame(width: 38 * unit, height: 38 * unit)
        }
    }

    private func pillRing(_ diameter: CGFloat) -> some View {
        Circle()
            .strokeBorder(MissedDosePageStyle.pillCoral, lineWidth: diameter * 0.068)
            .frame(width: diameter * 0.47, height: diameter * 0.47)
    }
}

/// A blister pack's outline, on board 2H's 34 pt grid.
private struct MissedDosePackGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = rect.width / 34
        return Path(roundedRect: CGRect(x: 3 * unit, y: 5 * unit, width: 28 * unit, height: 24 * unit), cornerRadius: 6 * unit)
    }
}

/// The pack's six pills, two rows of three.
private struct MissedDosePackDots: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = rect.width / 34
        var path = Path()
        for y in [13.0, 21.0] {
            for x in [11.0, 17.0, 23.0] {
                path.addEllipse(in: CGRect(x: (x - 2.6) * unit, y: (y - 2.6) * unit, width: 5.2 * unit, height: 5.2 * unit))
            }
        }
        return path
    }
}
