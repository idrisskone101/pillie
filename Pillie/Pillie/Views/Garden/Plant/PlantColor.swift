import Foundation

/// Watercolour wash colours: a part's drawn colour, aged by dryness and, for fruit and buds, ripeness.
enum PlantColor {
    struct RGB: Hashable, Sendable {
        var r: Double
        var g: Double
        var b: Double
    }

    /// Paint colour for a wash layer, as whole 0...255 channels. Ripeness applies to fruit and bud layers:
    /// with `unripe` they ripen from that kit's colours, otherwise the tomato's reds ripen from green.
    static func paint(_ hex: String, dryness: Double, ripeness: Double? = nil, unripe raw: UnripeColor? = nil) -> RGB {
        let dq = Int((dryness * 16).rounded(.toNearestOrAwayFromZero))
        let rq = ripeness.map { Int(($0 * 20).rounded(.toNearestOrAwayFromZero)) } ?? -1
        let key = Key(hex: hex, dq: dq, rq: rq, raw: raw?.id)
        if let hit = cache[key] { return hit }
        var rgb = Self.rgb(hex)
        let r = Double(rq) / 20
        if rq >= 0, let raw {
            let light = (rgb.r * 0.3 + rgb.g * 0.59 + rgb.b * 0.11) / 255
            let green = mix(raw.lo, raw.hi, clamp((light - 0.35) / 0.5, 0, 1))
            if let mid = raw.mid {
                rgb = r < 0.55 ? mix(green, mid, r / 0.55 * 0.8) : mix(mix(green, mid, 0.8), rgb, (r - 0.55) / 0.45)
            } else {
                rgb = mix(green, rgb, r)
            }
        } else if rq >= 0, let green = tomatoGreen[hex] {
            let orange = RGB(r: 236, g: 170, b: 58)
            rgb = r < 0.55
                ? mix(green, orange, r / 0.55 * 0.75)
                : mix(mix(green, orange, 0.75), rgb, (r - 0.55) / 0.45)
            if hex == "#fdd4c9" { rgb = mix(green, rgb, r) }
        }
        if dq > 0 { rgb = dry(rgb, Double(dq) / 16) }
        let painted = RGB(r: rgb.r.rounded(.towardZero), g: rgb.g.rounded(.towardZero), b: rgb.b.rounded(.towardZero))
        cache[key] = painted
        return painted
    }

    /// A plant drying out: whites go parchment, greens go straw, reds go rust, the rest go ochre.
    /// Past dried, everything greys: the plant is dead.
    static func dry(_ input: RGB, _ d: Double) -> RGB {
        let a = min(1, d / 2), b = clamp(d - 2, 0, 1), e = clamp(d - 3, 0, 1)
        let (h, ch, l) = hue(input)
        var rgb = input
        if ch < 46 && l > 0.62 {
            rgb = mix(rgb, RGB(r: 232, g: 212, b: 160), 0.6 * a)
            rgb = mix(rgb, RGB(r: 176, g: 146, b: 98), 0.75 * b)
        } else if h >= 58 && h < 170 {
            rgb = mix(rgb, RGB(r: 196, g: 176, b: 74), 0.62 * a)
            rgb = mix(rgb, RGB(r: 150, g: 116, b: 64), 0.7 * b)
        } else if h < 24 || h > 335 {
            rgb = mix(rgb, RGB(r: 182, g: 92, b: 58), 0.5 * a)
            rgb = mix(rgb, RGB(r: 120, g: 74, b: 52), 0.65 * b)
        } else {
            rgb = mix(rgb, RGB(r: 204, g: 164, b: 62), 0.5 * a)
            rgb = mix(rgb, RGB(r: 142, g: 112, b: 60), 0.65 * b)
        }
        if e > 0 { rgb = mix(rgb, RGB(r: 112, g: 98, b: 84), 0.62 * e) }
        return rgb
    }

    static func rgb(_ hex: String) -> RGB {
        let digits = hex.hasPrefix("#") ? hex.dropFirst() : Substring(hex)
        let value = UInt32(digits, radix: 16) ?? 0
        return RGB(r: Double(value >> 16 & 0xFF), g: Double(value >> 8 & 0xFF), b: Double(value & 0xFF))
    }

    private struct Key: Hashable {
        var hex: String
        var dq: Int
        var rq: Int
        var raw: String?
    }

    private static var cache: [Key: RGB] = [:]

    /// The green each tomato body layer starts from before it ripens.
    private static let tomatoGreen: [String: RGB] = [
        "#fc4a27": RGB(r: 168, g: 186, b: 52),
        "#f22412": RGB(r: 132, g: 158, b: 30),
        "#fd6843": RGB(r: 190, g: 202, b: 78),
        "#fdd4c9": RGB(r: 238, g: 240, b: 190),
    ]

    private static func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
        RGB(r: a.r + (b.r - a.r) * t, g: a.g + (b.g - a.g) * t, b: a.b + (b.b - a.b) * t)
    }

    private static func hue(_ c: RGB) -> (Double, Double, Double) {
        let mx = max(c.r, c.g, c.b), mn = min(c.r, c.g, c.b), ch = mx - mn
        var h = 0.0
        if ch > 0 {
            if mx == c.r {
                h = ((c.g - c.b) / ch).truncatingRemainder(dividingBy: 6)
            } else if mx == c.g {
                h = (c.b - c.r) / ch + 2
            } else {
                h = (c.r - c.g) / ch + 4
            }
            h *= 60
            if h < 0 { h += 360 }
        }
        return (h, ch, (mx + mn) / 510)
    }
}
