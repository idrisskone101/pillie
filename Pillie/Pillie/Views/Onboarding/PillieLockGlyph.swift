import SwiftUI

/// The icon set's `lock`, drawn in code so the welcome card can close its shackle.
/// SF Symbol effects do not apply to asset icons, and `lock-open` is `lock` with the
/// shackle stopped 150 degrees into its arc, so trimming the shackle path closes it.
struct PillieLockGlyph: View {
    let isLocked: Bool
    var size: CGFloat = 24
    /// The duotone body under the line. Clear leaves the line glyph.
    var bodyFill: Color = .clear

    var body: some View {
        let style = StrokeStyle(lineWidth: size / 12, lineCap: .round, lineJoin: .round)
        ZStack {
            LockBody().fill(bodyFill)
            LockBody().stroke(style: style)
            LockShackle()
                .trim(from: 0, to: isLocked ? 1 : LockShackle.openFraction)
                .stroke(style: style)
            LockKeyhole().stroke(style: style)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct LockBody: Shape {
    func path(in rect: CGRect) -> Path {
        let u = rect.width / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * u, y: y * u) }
        var path = Path()
        path.move(to: p(12, 10))
        path.addLine(to: p(16, 10))
        path.addCurve(to: p(19.414, 10.586), control1: p(17.886, 10), control2: p(18.828, 10))
        path.addCurve(to: p(20, 14), control1: p(20, 11.172), control2: p(20, 12.114))
        path.addLine(to: p(20, 18))
        path.addCurve(to: p(19.414, 21.414), control1: p(20, 19.886), control2: p(20, 20.828))
        path.addCurve(to: p(16, 22), control1: p(18.828, 22), control2: p(17.886, 22))
        path.addLine(to: p(8, 22))
        path.addCurve(to: p(4.586, 21.414), control1: p(6.114, 22), control2: p(5.172, 22))
        path.addCurve(to: p(4, 18), control1: p(4, 20.828), control2: p(4, 19.886))
        path.addLine(to: p(4, 14))
        path.addCurve(to: p(4.586, 10.586), control1: p(4, 12.114), control2: p(4, 11.172))
        path.addCurve(to: p(8, 10), control1: p(5.172, 10), control2: p(6.114, 10))
        path.closeSubpath()
        return path
    }
}

private struct LockShackle: Shape {
    /// Leg 3, half circle 4π, leg 3. Open stops 150 of the 180 degrees in.
    static let openFraction: CGFloat = (3 + 4 * .pi * 150 / 180) / (6 + 4 * .pi)

    func path(in rect: CGRect) -> Path {
        let u = rect.width / 24
        var path = Path()
        path.move(to: CGPoint(x: 8 * u, y: 10 * u))
        path.addLine(to: CGPoint(x: 8 * u, y: 7 * u))
        path.addArc(
            center: CGPoint(x: 12 * u, y: 7 * u),
            radius: 4 * u,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: 16 * u, y: 10 * u))
        return path
    }
}

private struct LockKeyhole: Shape {
    func path(in rect: CGRect) -> Path {
        let u = rect.width / 24
        var path = Path()
        path.move(to: CGPoint(x: 12 * u, y: 16 * u))
        path.addLine(to: CGPoint(x: 12.01 * u, y: 16 * u))
        return path
    }
}
