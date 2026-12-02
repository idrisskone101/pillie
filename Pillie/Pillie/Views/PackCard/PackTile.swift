//
//  PackTile.swift
//  Pillie
//

import SwiftUI

/// One blister tile, drawn at the Paper tile library's 42pt side, or the A2 card's
/// 40pt round blister when the surface has a palette. The card scales it to fit.
struct PackTile: View {
    static func designSide(a2: Bool) -> CGFloat { a2 ? 40 : 42 }

    let kind: PackDay.Kind
    let state: PackTileState
    let isCrunching: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.packCardSurface) private var surface

    private var face: Face {
        Face(kind: kind, state: state, isCrunching: isCrunching)
    }

    private static var designSide: CGFloat { designSide(a2: false) }

    var body: some View {
        if let palette = surface.palette {
            PackTileA2(face: face, palette: palette, cutout: surface.fill, reduceMotion: reduceMotion)
        } else {
            classic
        }
    }

    private var classic: some View {
        ZStack {
            ring
            ZStack {
                faceView(face)
                    .id(face)
                    .transition(.opacity)
            }
            // Stop motion: frames snap. An ambient withAnimation must not crossfade them.
            .transaction { transaction in
                if !reduceMotion { transaction.animation = nil }
            }
            badge
        }
        .frame(width: Self.designSide, height: Self.designSide)
        .scaleEffect(isCrunching ? 0.94 : 1)
        .animation(isCrunching || reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.4), value: isCrunching)
    }

    // MARK: Ring

    @ViewBuilder
    private var ring: some View {
        switch face {
        case .today, .todayBreak:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.white)
                .shadow(color: TileColor.todayShadow.opacity(0.45), radius: 8, y: 8)
                .overlay(outsideRing(PillieTheme.coral, width: 2.5))
                .transition(.opacity)
        case .logged:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.white)
                .overlay(outsideRing(PillieTheme.verifiedGreen, width: 2.5))
        case .late:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.white)
                .shadow(color: PillieTheme.amber.opacity(0.55), radius: 6)
                .overlay(outsideRing(PillieTheme.amber, width: 2))
        case .missed:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(PillieTheme.amber, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
        case .sealed, .popped, .crunch, .breakDay, .pastBreakDay:
            EmptyView()
        }
    }

    private func outsideRing(_ color: Color, width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 14 + width, style: .continuous)
            .strokeBorder(color, lineWidth: width)
            .padding(-width)
    }

    // MARK: Face

    @ViewBuilder
    private func faceView(_ face: Face) -> some View {
        switch face {
        case .sealed(let asset):
            pill(asset, drawn: 72, clipRadius: 12, side: Self.designSide)
        case .popped:
            pill(.popped, drawn: 72, clipRadius: 12, side: Self.designSide)
                .opacity(0.5)
        case .crunch:
            pill(.crunch, drawn: 54, clipRadius: 12, side: Self.designSide)
        case .today(let asset):
            pill(asset, drawn: 76, clipRadius: 14, side: Self.designSide)
        case .logged:
            pill(.popped, drawn: 72, clipRadius: 14, side: Self.designSide)
        case .late(let asset):
            pill(asset, drawn: 72, clipRadius: 14, side: Self.designSide)
        case .missed(let asset):
            pill(asset, drawn: 72, clipRadius: 12, side: Self.designSide - 4)
                .saturation(0.25)
                .opacity(0.7)
        case .breakDay:
            breakSlot(fill: TileColor.breakFill, stroke: TileColor.breakStroke)
        case .pastBreakDay:
            breakSlot(fill: TileColor.breakFill, stroke: TileColor.breakStroke)
                .opacity(0.5)
        case .todayBreak:
            breakSlot(fill: TileColor.todayBreakFill, stroke: TileColor.todayBreakStroke)
        }
    }

    private func pill(_ asset: PillAsset, drawn: CGFloat, clipRadius: CGFloat, side: CGFloat) -> some View {
        Image(asset.rawValue)
            .resizable()
            .interpolation(.high)
            .frame(width: drawn, height: drawn)
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: clipRadius, style: .continuous))
    }

    private func breakSlot(fill: Color, stroke: Color) -> some View {
        Circle()
            .fill(fill)
            .overlay(Circle().strokeBorder(stroke, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
            .frame(width: 30, height: 30)
    }

    // MARK: Badge

    @ViewBuilder
    private var badge: some View {
        ZStack {
            switch face {
            case .logged:
                CheckBadge()
                    .offset(x: 28 + 10 - Self.designSide / 2, y: -6 + 10 - Self.designSide / 2)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
            case .late:
                ClockBadge()
                    .offset(x: 22 + 11 - Self.designSide / 2, y: -2 + 11 - Self.designSide / 2)
                    .transition(.opacity)
            default:
                EmptyView()
            }
        }
    }
}

// MARK: - Face model

fileprivate enum PillAsset: String {
    case active = "PackTileActive"
    case sugar = "PackTilePlacebo"
    case popped = "PackTilePopped"
    case crunch = "PackTileCrunch"
}

/// Everything a tile can draw. Pill-free days never show logged, late, or missed.
fileprivate enum Face: Hashable {
    case sealed(PillAsset)
    case popped
    case crunch
    case today(PillAsset)
    case logged
    case late(PillAsset)
    case missed(PillAsset)
    case breakDay
    case pastBreakDay
    case todayBreak

    init(kind: PackDay.Kind, state: PackTileState, isCrunching: Bool) {
        let asset: PillAsset = kind == .sugarPill ? .sugar : .active
        if kind == .noPill {
            switch state {
            case .today, .logged: self = .todayBreak
            case .popped: self = .pastBreakDay
            case .sealed, .late, .missed: self = .breakDay
            }
            return
        }
        if isCrunching {
            self = .crunch
            return
        }
        switch state {
        case .sealed: self = .sealed(asset)
        case .popped: self = .popped
        case .today: self = .today(asset)
        case .logged: self = .logged
        case .late: self = .late(asset)
        case .missed: self = .missed(asset)
        }
    }
}

private enum TileColor {
    static let todayShadow = Color(hex: "F09A94")
    static let breakFill = Color(hex: "F7F6F4")
    static let breakStroke = Color(hex: "CFCBC7")
    static let todayBreakFill = Color(hex: "FFF6F4")
    static let todayBreakStroke = Color(hex: "F0A8A2")
}

// MARK: - Badges

private struct CheckBadge: View {
    var body: some View {
        Circle()
            .fill(PillieTheme.verifiedGreen)
            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            .overlay(
                BadgeGlyph.check
                    .stroke(.white, style: StrokeStyle(lineWidth: 3.4 * 11 / 24, lineCap: .round, lineJoin: .round))
                    .frame(width: 11, height: 11)
            )
            .frame(width: 20, height: 20)
    }
}

private struct ClockBadge: View {
    var body: some View {
        Circle()
            .fill(PillieTheme.amber)
            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            .shadow(color: .black.opacity(0.12), radius: 2, y: 2)
            .overlay(
                BadgeGlyph.clock
                    .stroke(.white, style: StrokeStyle(lineWidth: 3 * 13 / 24, lineCap: .round, lineJoin: .round))
                    .frame(width: 13, height: 13)
            )
            .frame(width: 22, height: 22)
    }
}

/// Glyph paths from the Paper tile library, authored in a 24pt view box.
private enum BadgeGlyph: Shape {
    case check
    case clock
    /// The taken badge's check: the board's 24 box cropped to the circle's outer edge (1 to 23).
    case takenCheck

    func path(in rect: CGRect) -> Path {
        var path = Path()
        switch self {
        case .check:
            path.move(to: CGPoint(x: 5, y: 12.5))
            path.addLine(to: CGPoint(x: 9.5, y: 17))
            path.addLine(to: CGPoint(x: 19, y: 7.5))
        case .clock:
            path.addEllipse(in: CGRect(x: 3, y: 3, width: 18, height: 18))
            path.move(to: CGPoint(x: 12, y: 7))
            path.addLine(to: CGPoint(x: 12, y: 12))
            path.addLine(to: CGPoint(x: 15, y: 14))
        case .takenCheck:
            path.move(to: CGPoint(x: 6.5, y: 11.5))
            path.addLine(to: CGPoint(x: 9.5, y: 14.5))
            path.addLine(to: CGPoint(x: 15.5, y: 8.5))
            return path.applying(CGAffineTransform(scaleX: rect.width / 22, y: rect.height / 22))
        }
        return path.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
    }
}

// MARK: - A2

/// The A2 tile: a round blister cut from the same photos, with no white plate,
/// so it sits on the card's colour (Paper "A2 · Touch, refined").
private struct PackTileA2: View {
    static let side: CGFloat = 40

    let face: Face
    let palette: PackCardPalette
    /// The card colour, cut around the badges.
    let cutout: Color
    let reduceMotion: Bool

    var body: some View {
        ZStack {
            ring
            ZStack {
                faceView
                    .id(face)
                    .transition(.opacity)
            }
            .transaction { transaction in
                if !reduceMotion { transaction.animation = nil }
            }
            badge
        }
        .frame(width: Self.side, height: Self.side)
    }

    @ViewBuilder
    private var ring: some View {
        switch face {
        case .today, .late:
            Circle().strokeBorder(palette.todayRing, lineWidth: 2.5).padding(-3)
        case .logged:
            // The green ring closes around the landed pill (ENG-251).
            Circle().strokeBorder(palette.takenRing, lineWidth: 2.5).padding(-3)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .scale(scale: ShakeMotion.ringFrom).combined(with: .opacity).animation(ShakeMotion.ringIn),
                    removal: .opacity
                ))
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var faceView: some View {
        switch face {
        case .sealed(let asset), .today(let asset), .late(let asset):
            blister(asset)
        case .popped, .logged:
            blister(.popped)
        case .crunch:
            Image(PillAsset.crunch.rawValue)
                .resizable()
                .interpolation(.high)
                .frame(width: 54 * Self.side / 42, height: 54 * Self.side / 42)
                .frame(width: Self.side, height: Self.side)
                .clipShape(Circle())
        case .missed(let asset):
            blister(asset)
                .overlay {
                    Circle()
                        .fill(palette.missedVeil)
                        .overlay(Circle().strokeBorder(palette.missedRing, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                        .padding(-2)
                }
        case .breakDay:
            Circle().strokeBorder(palette.breakAhead, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
        case .pastBreakDay:
            Circle()
                .fill(palette.breakPastFill)
                .overlay(Circle().strokeBorder(palette.breakPastStroke, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
        case .todayBreak:
            Circle()
                .fill(.white)
                .overlay(Circle().strokeBorder(palette.breakToday, lineWidth: 2))
                .overlay(Circle().fill(palette.breakToday).frame(width: 8, height: 8))
        }
    }

    private func blister(_ asset: PillAsset) -> some View {
        PackBlisterPhoto(asset: asset, side: Self.side)
    }

    @ViewBuilder
    private var badge: some View {
        ZStack {
            switch face {
            case .today, .late:
                TapBadge(cutout: cutout)
                    .offset(x: 17, y: 17)
                    .transition(.opacity)
            case .logged:
                // Scales up on its own spot (the anchor follows the offset), once the ring is closing.
                TakenBadge(cutout: cutout)
                    .offset(x: 20, y: -20)
                    .transition(reduceMotion ? .opacity : .asymmetric(
                        insertion: .scale(scale: 0.01, anchor: UnitPoint(x: 0.5 + 20 / 18, y: 0.5 - 20 / 18))
                            .animation(PillieMotion.animation(for: .rewardSpring).delay(ShakeMotion.badgeAfterRing)),
                        removal: .opacity
                    ))
            default:
                EmptyView()
            }
        }
    }
}

/// The A2 blister cut from its photo: the photos are 288 px with the blister 157 px across.
private struct PackBlisterPhoto: View {
    let asset: PillAsset
    let side: CGFloat

    var body: some View {
        Image(asset.rawValue)
            .resizable()
            .interpolation(.high)
            .frame(width: side / 0.545, height: side / 0.545)
            .frame(width: side, height: side)
            .clipShape(Circle())
    }
}

/// Today's blister at any size, for the shake screen's travelling pill (ENG-266).
struct PackTodayBlister: View {
    let kind: PackDay.Kind
    let isPopped: Bool
    let side: CGFloat

    var body: some View {
        PackBlisterPhoto(asset: isPopped ? .popped : kind == .sugarPill ? .sugar : .active, side: side)
    }
}

/// The check on today's taken pill: pale green with a sage line, cut out of the
/// card by a 2 pt ring in the card's colour (ENG-257, "A2 · States and modules").
private struct TakenBadge: View {
    let cutout: Color

    var body: some View {
        Circle()
            .fill(PillieTheme.IconTone.sage.fill)
            .overlay(Circle().strokeBorder(PillieTheme.IconTone.sage.line, lineWidth: 1.5))
            .overlay(
                BadgeGlyph.takenCheck
                    .stroke(PillieTheme.IconTone.sage.line, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            )
            .frame(width: 16.5, height: 16.5)
            .padding(0.75)
            .background(Circle().fill(cutout).padding(-2))
    }
}

/// The hand on today's pill: the tap cue the board picked (tap B).
private struct TapBadge: View {
    let cutout: Color

    var body: some View {
        Circle()
            .fill(PillieTheme.textPrimary)
            .overlay(Circle().strokeBorder(cutout, lineWidth: 2))
            .overlay(PillieIcon(.tapHand, tone: .white, size: 12))
            .frame(width: 22, height: 22)
            .dynamicTypeSize(.large)
    }
}
