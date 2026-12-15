//
//  PaywallCheckmark.swift
//  Pillie
//

import SwiftUI

/// Paper's check, `M9 21l7.5 7.5L31 13` on a 40 pt grid.
struct PaywallCheckmark: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 40
        var path = Path()
        path.move(to: CGPoint(x: 9 * scale, y: 21 * scale))
        path.addLine(to: CGPoint(x: 16.5 * scale, y: 28.5 * scale))
        path.addLine(to: CGPoint(x: 31 * scale, y: 13 * scale))
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }

    /// Paper strokes 6 on the 40 pt grid, so the line scales with the drawn size.
    static func stroke(size: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: 6 / 40 * size, lineCap: .round, lineJoin: .round)
    }
}
