//
//  TabCapsuleView.swift
//  Pillie
//

import SwiftUI
import UIKit

/// The floating tab capsule: dark glass, the coral pill, and the icons.
///
/// It is UIKit so the pill and the capsule start in the same turn as the pane
/// slide and are interpolated by the render server, like the slide itself.
/// Every painted piece is one stretchable bitmap, so a movement only changes
/// layer geometry. The tab buttons sit above it in SwiftUI (`PillieTabBar`),
/// and `TabCapsuleTouchPad` hands it the finger.
final class TabCapsuleView: UIView {
    struct Style: Equatable {
        var layout: TabCapsuleLayout
        var reduceTransparency: Bool
        /// Reduce Motion or a constrained device: the pill fades between tabs
        /// and the capsule keeps its width.
        var calmMotion: Bool
    }

    private var style: Style
    /// Where the pill rests. Under a finger, the tab nearest to it.
    private var selectedIndex = 0
    private var hold: Hold?

    /// A finger on the capsule.
    private struct Hold {
        /// The tab the pill left.
        let origin: Int
        /// Where the finger holds the pill, in the capsule's space.
        /// Nil with calm motion: the pill is not carried, it hops between tabs.
        var x: CGFloat?
    }

    private let shadowView = UIImageView(image: TabCapsuleArt.capsuleShadow)
    /// Widens and returns as one piece when the capsule breathes.
    private let glassHost = UIView()
    private var material: UIView?
    private let chromeView = UIImageView()
    /// Keeps its size while the glass breathes, so tabs and icons stay put.
    private let tabsView = UIView()
    private let pillView = UIView()
    /// Clear glass over the held pill. Hidden at rest, so a tab switch still only moves layers.
    private var lensView: UIView?
    private let inkIconsView = UIView()
    private let inkMask = CALayer()
    private var whiteIcons: [UIImageView] = []
    private var inkIcons: [UIImageView] = []

    init(style: Style, glyphs: [PillieIcon.Glyph]) {
        self.style = style
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        backgroundColor = .clear

        addSubview(shadowView)
        addSubview(glassHost)
        chromeView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        glassHost.addSubview(chromeView)
        addSubview(tabsView)

        whiteIcons = glyphs.map { Self.iconView($0, tint: .white) }
        whiteIcons.forEach(tabsView.addSubview)

        pillView.layer.contents = TabCapsuleArt.pill.cgImage
        pillView.layer.contentsScale = TabCapsuleArt.pill.scale
        pillView.layer.contentsCenter = TabCapsuleArt.pillStretch
        tabsView.addSubview(pillView)

        inkIcons = glyphs.map { Self.iconView($0, tint: TabCapsuleArt.ink) }
        inkIcons.forEach(inkIconsView.addSubview)
        inkMask.contents = TabCapsuleArt.pillMask.cgImage
        inkMask.contentsScale = TabCapsuleArt.pillMask.scale
        inkMask.contentsCenter = TabCapsuleArt.pillStretch
        inkIconsView.layer.mask = inkMask
        tabsView.addSubview(inkIconsView)

        installMaterial()
        installLens()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("TabCapsuleView is code-only")
    }

    func adopt(_ newStyle: Style) {
        guard newStyle != style else { return }
        let materialChanged = newStyle.reduceTransparency != style.reduceTransparency
        style = newStyle
        if materialChanged {
            installMaterial()
            installLens()
        }
        setNeedsLayout()
    }

    func select(index: Int, animated: Bool) {
        let previous = selectedIndex
        selectedIndex = index
        guard animated, index != previous, bounds.width > 0 else {
            placePill()
            return
        }
        let from = style.layout.tabFrame(at: previous).midX
        let to = style.layout.tabFrame(at: index).midX
        placePill()
        if style.calmMotion {
            fadePill(from: from, to: to)
        } else {
            stretchPill(by: to - from)
            breathe(by: TabCapsuleLayout.breath(steps: abs(index - previous)))
        }
    }

    // MARK: - A finger on the capsule (F7)

    /// The pill lifts under the finger and follows it one to one.
    /// Returns the tab under the finger when it is not the one the pill left.
    func beginHold(at x: CGFloat) -> Int? {
        guard hold == nil else { return nil }
        let origin = selectedIndex
        guard !style.calmMotion else {
            hold = Hold(origin: origin, x: nil)
            return moveHold(to: x)
        }
        let rest = pillGeometry
        hold = Hold(origin: origin, x: style.layout.pillCenter(under: x))
        selectedIndex = style.layout.nearestTab(toX: x)
        placePill()
        settlePill(from: rest, on: .commitSpring)
        // The pill springs to the finger first. The lens waits until they are in register,
        // so a touch that starts on another tab never shows glass ahead of the pill.
        showLens(true, after: abs(rest.center.x - pillGeometry.center.x) > Self.inRegister ? Self.pillCatchUp : 0)
        return selectedIndex == origin ? nil : selectedIndex
    }

    /// Returns the tab now nearest the finger, when that changed.
    func moveHold(to x: CGFloat) -> Int? {
        guard let hold else { return nil }
        let previous = selectedIndex
        let nearest = style.layout.nearestTab(toX: x)
        selectedIndex = nearest
        if hold.x == nil {
            guard nearest != previous else { return nil }
            placePill()
            fadePill(
                from: style.layout.tabFrame(at: previous).midX,
                to: style.layout.tabFrame(at: nearest).midX
            )
            return nearest
        }
        self.hold?.x = style.layout.pillCenter(under: x)
        placePill()
        return nearest == previous ? nil : nearest
    }

    /// The finger lifts: the pill lands on the nearest tab, starting from the finger's speed.
    func endHold(velocity: CGFloat) -> Int {
        guard let hold else { return selectedIndex }
        land(on: selectedIndex, from: hold, velocity: velocity)
        breathe(by: style.calmMotion ? 0 : TabCapsuleLayout.breath(steps: abs(selectedIndex - hold.origin)))
        return selectedIndex
    }

    /// The touch was taken away: the pill goes back to the tab it left.
    func cancelHold() {
        guard let hold else { return }
        land(on: hold.origin, from: hold, velocity: 0)
    }

    private func land(on index: Int, from hold: Hold, velocity: CGFloat) {
        let held = pillGeometry
        let previous = selectedIndex
        self.hold = nil
        selectedIndex = index
        placePill()
        guard hold.x != nil else {
            if index != previous {
                fadePill(
                    from: style.layout.tabFrame(at: previous).midX,
                    to: style.layout.tabFrame(at: index).midX
                )
            }
            return
        }
        settlePill(from: held, on: .pillBack, velocity: velocity)
        showLens(false)
    }

    /// The shake screen grows over the capsule: it fades and drops 12 pt in 160 ms,
    /// and comes back the same way from 200 to 400 ms of the way back (ENG-251).
    /// With calm motion the screen cross-fades over it, so it stays put.
    /// A cover that fills the screen hides the capsule itself, so with calm motion the capsule
    /// stays put under it. `fades` is for a cover the capsule floats over: it fades without moving,
    /// and comes back as the cover goes home, over the length of Surface close, not after it.
    func setCovered(_ covered: Bool, fades: Bool = false) {
        guard !style.calmMotion else {
            if fades { UIView.animate(withDuration: 0.16) { self.alpha = covered ? 0 : 1 } }
            return
        }
        let comesBack = fades ? PillieMotion.profile(for: .surfaceClose).duration : ShakeMotion.capsuleIn
        UIView.animate(
            withDuration: covered ? ShakeMotion.capsuleOut : comesBack,
            delay: covered || fades ? 0 : ShakeMotion.capsuleInDelay,
            options: [covered ? .curveEaseIn : .curveEaseOut, .beginFromCurrentState]
        ) {
            self.alpha = covered ? 0 : 1
            self.transform = covered && !fades ? CGAffineTransform(translationX: 0, y: ShakeMotion.capsuleDrop) : .identity
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = style.layout.capsuleSize
        let capsule = CGRect(
            x: ((bounds.width - size.width) / 2).rounded(),
            y: TabCapsuleLayout.topInset,
            width: size.width,
            height: size.height
        )
        setCapsuleWidth(size.width, around: capsule)
        tabsView.frame = capsule
        inkIconsView.frame = tabsView.bounds
        for index in whiteIcons.indices {
            let slot = style.layout.tabFrame(at: index)
            let icon = CGRect(
                x: slot.midX - TabCapsuleLayout.iconSize / 2,
                y: slot.midY - TabCapsuleLayout.iconSize / 2,
                width: TabCapsuleLayout.iconSize,
                height: TabCapsuleLayout.iconSize
            )
            whiteIcons[index].frame = icon
            inkIcons[index].frame = icon
        }
        placePill()
    }

    // MARK: - Material

    private func installMaterial() {
        material?.removeFromSuperview()
        let view: UIView
        if style.reduceTransparency {
            view = UIView()
            view.backgroundColor = TabCapsuleArt.ink
            chromeView.image = TabCapsuleArt.rimChrome
        } else if #available(iOS 26.0, *) {
            let glass = UIGlassEffect(style: .regular)
            glass.tintColor = TabCapsuleArt.ink.withAlphaComponent(TabCapsuleArt.tintAlpha)
            view = UIVisualEffectView(effect: glass)
            view.overrideUserInterfaceStyle = .dark
            chromeView.image = TabCapsuleArt.glassChrome
        } else {
            let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
            let tint = UIView(frame: blur.bounds)
            tint.backgroundColor = TabCapsuleArt.ink.withAlphaComponent(TabCapsuleArt.tintAlpha)
            tint.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            blur.contentView.addSubview(tint)
            view = blur
            chromeView.image = TabCapsuleArt.glassChrome
        }
        if #available(iOS 26.0, *) {
            view.cornerConfiguration = .capsule()
        } else {
            view.layer.cornerRadius = style.layout.capsuleSize.height / 2
            view.layer.cornerCurve = .circular
        }
        view.clipsToBounds = true
        view.frame = glassHost.bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        glassHost.insertSubview(view, at: 0)
        material = view
    }

    private func installLens() {
        lensView?.removeFromSuperview()
        lensView = nil
        guard !style.reduceTransparency, #available(iOS 26.0, *) else { return }
        let glass = UIGlassEffect(style: .clear)
        glass.tintColor = TabCapsuleArt.coral.withAlphaComponent(TabCapsuleArt.lensTintAlpha)
        let lens = UIVisualEffectView(effect: glass)
        lens.cornerConfiguration = .capsule()
        lens.isUserInteractionEnabled = false
        lens.isHidden = true
        lens.alpha = 0
        tabsView.insertSubview(lens, aboveSubview: pillView)
        lensView = lens
    }

    /// The glass samples what is behind its own frame, so it is sized, never scaled.
    private func setLens(_ geometry: (center: CGPoint, scale: CGFloat)) {
        lensView?.bounds = CGRect(
            x: 0,
            y: 0,
            width: TabCapsuleLayout.tabSize.width * geometry.scale,
            height: TabCapsuleLayout.tabSize.height * geometry.scale
        )
        lensView?.center = geometry.center
    }

    private func showLens(_ shown: Bool, after delay: TimeInterval = 0) {
        guard let lensView else { return }
        if shown { lensView.isHidden = false }
        UIView.animate(
            withDuration: shown ? Self.lensIn : Self.lensOut,
            delay: delay,
            options: [.beginFromCurrentState, .curveLinear]
        ) {
            lensView.alpha = shown ? 1 : 0
        } completion: { _ in
            if self.hold?.x == nil { lensView.isHidden = true }
        }
    }

    private static let lensIn: TimeInterval = 0.12
    private static let lensOut: TimeInterval = 0.16
    /// How long the Commit spring takes to bring the pill under the finger.
    private static let pillCatchUp: TimeInterval = 0.25
    /// Closer than this, the pill is already under the finger.
    private static let inRegister: CGFloat = 4
    /// The held pill grows this much, like the system bar's lens.
    private static let holdScale: CGFloat = 1.16

    // MARK: - Geometry

    private func setCapsuleWidth(_ width: CGFloat, around capsule: CGRect? = nil) {
        let rest = capsule ?? tabsView.frame
        let frame = rest.insetBy(dx: (rest.width - width) / 2, dy: 0)
        glassHost.frame = frame
        shadowView.frame = frame.insetBy(
            dx: -TabCapsuleArt.shadowOutset,
            dy: -TabCapsuleArt.shadowOutset
        )
    }

    /// The pill's centre and scale: on its tab, or lifted under the finger.
    private var pillGeometry: (center: CGPoint, scale: CGFloat) {
        let slot = style.layout.tabFrame(at: selectedIndex)
        guard let x = hold?.x else { return (CGPoint(x: slot.midX, y: slot.midY), 1) }
        return (CGPoint(x: x, y: slot.midY), Self.holdScale)
    }

    /// The pill and the ink mask that follows it.
    private var pillLayers: [CALayer] { [pillView.layer, inkMask] }

    private func placePill() {
        let geometry = pillGeometry
        let painted = TabCapsuleLayout.tabSize.width + TabCapsuleArt.pillOutset * 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for layer in pillLayers {
            layer.bounds = CGRect(
                x: 0,
                y: 0,
                width: painted,
                height: TabCapsuleLayout.tabSize.height + TabCapsuleArt.pillOutset * 2
            )
            layer.position = geometry.center
            layer.setValue(geometry.scale, forKeyPath: "transform.scale")
        }
        CATransaction.commit()
        // The lens follows a held pill only. On release it fades out where the finger left it.
        guard hold?.x != nil else { return }
        UIView.performWithoutAnimation { setLens(geometry) }
    }

    // MARK: - Motion

    /// The pill already sits on the new tab. Each edge gets its own spring back
    /// from where it was, so the edge facing the new tab arrives first and the
    /// pill stretches in between. Additive, so a tap mid-flight blends in.
    private func stretchPill(by delta: CGFloat) {
        let front = PillieMotion.profile(for: .pillFront)
        let back = PillieMotion.profile(for: .pillBack)
        let reach = abs(delta)
        for layer in [pillView.layer, inkMask] {
            layer.add(Self.spring(front, "position.x", from: -delta / 2), forKey: nil)
            layer.add(Self.spring(back, "position.x", from: -delta / 2), forKey: nil)
            layer.add(Self.spring(front, "bounds.size.width", from: -reach), forKey: nil)
            layer.add(Self.spring(back, "bounds.size.width", from: reach), forKey: nil)
        }
    }

    /// The pill already sits where it is going. It springs there from `old`:
    /// lifting under a finger, or landing on a tab from the finger's speed.
    private func settlePill(
        from old: (center: CGPoint, scale: CGFloat),
        on semantic: PillieMotion.Semantic,
        velocity: CGFloat = 0
    ) {
        let new = pillGeometry
        let profile = PillieMotion.profile(for: semantic)
        let travel = old.center.x - new.center.x
        for layer in pillLayers {
            if travel != 0 {
                let move = Self.spring(profile, "position.x", from: travel)
                // CASpringAnimation counts speed in travels per second, towards the end value.
                if abs(travel) > 1 {
                    move.initialVelocity = min(max(-velocity / travel, -20), 20)
                    move.duration = move.settlingDuration
                }
                layer.add(move, forKey: nil)
            }
            if old.scale != new.scale {
                layer.add(Self.spring(profile, "transform.scale", from: old.scale - new.scale), forKey: nil)
            }
        }
    }

    private static func spring(
        _ profile: PillieMotion.Profile,
        _ keyPath: String,
        from offset: CGFloat
    ) -> CASpringAnimation {
        let animation = CASpringAnimation(
            perceptualDuration: profile.response ?? profile.duration,
            bounce: 1 - (profile.dampingFraction ?? 1)
        )
        animation.keyPath = keyPath
        animation.fromValue = offset
        animation.toValue = 0
        animation.isAdditive = true
        animation.duration = animation.settlingDuration
        return animation
    }

    private static let breathIn: TimeInterval = 0.085

    /// Both halves are committed now. The return waits out the widening on the
    /// render server, so no completion handler has to run mid-movement.
    private func breathe(by amount: CGFloat) {
        guard amount > 0 else { return }
        let rest = style.layout.capsuleSize.width
        UIView.animate(
            withDuration: Self.breathIn,
            delay: 0,
            options: [.curveEaseOut, .allowUserInteraction]
        ) {
            self.setCapsuleWidth(rest + amount)
            self.glassHost.layoutIfNeeded()
        }
        let back = PillieMotion.profile(for: .capsuleReturn)
        UIView.animate(
            springDuration: back.response ?? back.duration,
            bounce: 1 - (back.dampingFraction ?? 1),
            initialSpringVelocity: 0,
            delay: Self.breathIn,
            options: [.allowUserInteraction]
        ) {
            self.setCapsuleWidth(rest)
            self.glassHost.layoutIfNeeded()
        }
    }

    private static let fadeKey = "calmFade"
    private static let fade: TimeInterval = 0.08

    private func fadePill(from: CGFloat, to: CGFloat) {
        let hop = CAKeyframeAnimation(keyPath: "position.x")
        hop.values = [from, to]
        hop.keyTimes = [0, 0.5]
        hop.calculationMode = .discrete
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [1, 0, 1]
        fade.keyTimes = [0, 0.5, 1]
        let group = CAAnimationGroup()
        group.animations = [hop, fade]
        group.duration = Self.fade * 2
        for layer in [pillView.layer, inkMask] {
            layer.add(group, forKey: Self.fadeKey)
        }
    }

    private static func iconView(_ glyph: PillieIcon.Glyph, tint: UIColor) -> UIImageView {
        let view = UIImageView(image: glyph.lineTemplateImage)
        view.tintColor = tint
        view.contentMode = .scaleAspectFit
        return view
    }
}

/// The capsule's painted pieces, drawn once. Values are the Paper board's.
@MainActor
private enum TabCapsuleArt {
    static let ink = UIColor(PillieTheme.textPrimary)
    static let coral = UIColor(PillieTheme.coral)
    static let tintAlpha: CGFloat = 0.8
    /// The held pill's clear glass, tinted so the pill stays coral under it.
    static let lensTintAlpha: CGFloat = 0.4

    /// Room around the pill bitmap for its shadow.
    static let pillOutset: CGFloat = 10
    /// Room around the capsule for its shadows (y 10, blur 24).
    static let shadowOutset: CGFloat = 36

    private static let pillSize = TabCapsuleLayout.tabSize
    private static let capsuleHeight =
        TabCapsuleLayout.tabSize.height + (TabCapsuleLayout.padding + TabCapsuleLayout.rim) * 2

    /// The middle of the pill stretches. Its round ends keep their shape.
    static let pillStretch: CGRect = {
        let width = pillSize.width + pillOutset * 2
        let cap = pillOutset + pillSize.height / 2
        return CGRect(x: cap / width, y: 0, width: (width - cap * 2) / width, height: 1)
    }()

    static let pill: UIImage = pillCanvas { context, rect, path in
        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 0, height: 2),
            blur: 6,
            color: ink.withAlphaComponent(0.25).cgColor
        )
        coral.setFill()
        path.fill()
        context.restoreGState()

        path.addClip()
        drawGradient(
            in: context,
            from: rect.minY,
            to: rect.minY + rect.height * 0.58,
            stops: [(0, 0.38), (1, 0)]
        )
        innerEdge(path, in: context, offsetY: 1, blur: 0, color: UIColor.white.withAlphaComponent(0.7))
        innerEdge(
            path,
            in: context,
            offsetY: -1,
            blur: 2,
            color: UIColor(red: 0xD6 / 255, green: 0x6E / 255, blue: 0x68 / 255, alpha: 0.35)
        )
    }

    static let pillMask: UIImage = pillCanvas { _, _, path in
        UIColor.black.setFill()
        path.fill()
    }

    static let glassChrome: UIImage = chrome(sheen: true, edgeLight: true)
    static let rimChrome: UIImage = chrome(sheen: false, edgeLight: false)

    static let capsuleShadow: UIImage = {
        let height = capsuleHeight
        let size = CGSize(width: height + 2 + shadowOutset * 2, height: height + shadowOutset * 2)
        let rect = CGRect(origin: .zero, size: size).insetBy(dx: shadowOutset, dy: shadowOutset)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: height / 2)
        let image = UIGraphicsImageRenderer(size: size).image { renderer in
            let context = renderer.cgContext
            for (y, blur, alpha) in [(10.0, 24.0, 0.28), (2.0, 6.0, 0.18)] {
                context.saveGState()
                context.setShadow(
                    offset: CGSize(width: 0, height: y),
                    blur: blur,
                    color: ink.withAlphaComponent(alpha).cgColor
                )
                UIColor.black.setFill()
                path.fill()
                context.restoreGState()
            }
            // The glass is see-through, so the shadow must not show under it.
            context.setBlendMode(.clear)
            path.fill()
        }
        let cap = shadowOutset + height / 2
        return image.resizableImage(
            withCapInsets: UIEdgeInsets(top: 0, left: cap, bottom: 0, right: cap),
            resizingMode: .stretch
        )
    }()

    private static func pillCanvas(
        _ draw: (CGContext, CGRect, UIBezierPath) -> Void
    ) -> UIImage {
        let size = CGSize(
            width: pillSize.width + pillOutset * 2,
            height: pillSize.height + pillOutset * 2
        )
        let rect = CGRect(origin: .zero, size: size).insetBy(dx: pillOutset, dy: pillOutset)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: rect.height / 2)
        return UIGraphicsImageRenderer(size: size).image { renderer in
            draw(renderer.cgContext, rect, path)
        }
    }

    private static func chrome(sheen: Bool, edgeLight: Bool) -> UIImage {
        let height = capsuleHeight
        let size = CGSize(width: height + 2, height: height)
        let rect = CGRect(origin: .zero, size: size)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: height / 2)
        let image = UIGraphicsImageRenderer(size: size).image { renderer in
            let context = renderer.cgContext
            path.addClip()
            if sheen {
                drawGradient(
                    in: context,
                    from: rect.minY,
                    to: rect.maxY,
                    stops: [(0, 0.13), (0.46, 0.02), (1, 0.05)]
                )
            }
            if edgeLight {
                let inner = UIBezierPath(
                    roundedRect: rect.insetBy(dx: 1, dy: 1),
                    cornerRadius: height / 2 - 1
                )
                context.saveGState()
                inner.addClip()
                innerEdge(inner, in: context, offsetY: 1, blur: 0, color: UIColor.white.withAlphaComponent(0.3))
                innerEdge(inner, in: context, offsetY: -1, blur: 0, color: UIColor.white.withAlphaComponent(0.07))
                context.restoreGState()
            }
            let rim = UIBezierPath(
                roundedRect: rect.insetBy(dx: 0.5, dy: 0.5),
                cornerRadius: height / 2 - 0.5
            )
            rim.lineWidth = 1
            UIColor.white.withAlphaComponent(0.2).setStroke()
            rim.stroke()
        }
        return image.resizableImage(
            withCapInsets: UIEdgeInsets(top: 0, left: height / 2, bottom: 0, right: height / 2),
            resizingMode: .stretch
        )
    }

    /// A vertical white gradient. `stops` are (location, alpha).
    private static func drawGradient(
        in context: CGContext,
        from top: CGFloat,
        to bottom: CGFloat,
        stops: [(CGFloat, CGFloat)]
    ) {
        let colors = stops.map { UIColor.white.withAlphaComponent($0.1).cgColor } as CFArray
        let locations = stops.map(\.0)
        guard let gradient = CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
            colors: colors,
            locations: locations
        ) else { return }
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: top),
            end: CGPoint(x: 0, y: bottom),
            options: []
        )
    }

    /// A CSS inset shadow: the shadow that everything outside `path` casts
    /// into it. The caller clips to the shape first.
    private static func innerEdge(
        _ path: UIBezierPath,
        in context: CGContext,
        offsetY: CGFloat,
        blur: CGFloat,
        color: UIColor
    ) {
        let outside = UIBezierPath(rect: path.bounds.insetBy(dx: -40, dy: -40))
        outside.append(path)
        outside.usesEvenOddFillRule = true
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: offsetY), blur: blur, color: color.cgColor)
        UIColor.black.setFill()
        outside.fill()
        context.restoreGState()
    }
}
