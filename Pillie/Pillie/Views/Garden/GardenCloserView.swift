import SwiftUI
import UIKit

/// One shelf up close, over the Garden tab: the travelling shelf, and around it the shelf's name,
/// a label under each pot, the dots and the tools. The wall stays where it was underneath.
struct GardenCloserView<Tray: View>: View {
    let closer: GardenCloser
    let scene: GardenScene
    let garden: Garden
    /// The wall's window. A shelf dipping under a finger, or settling back, stays inside it.
    let wallClip: CGRect
    /// What VoiceOver does to a pot from its actions, as on the wall.
    let perform: (GardenPotAction, Int) -> Void
    /// The shelf's name, the back button and the seeds. The onboarding sample keeps its own words over the shelf.
    var showsHeader = true
    @ViewBuilder let tray: Tray

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if let closeUp = closer.closeUp {
            ZStack {
                // As wide as the whole shelf up close, so a slide moves the drawing and draws nothing again.
                Color.clear
                    .overlay(alignment: .topLeading) {
                        GardenCloserShelf(
                            scene: scene, closeUp: closeUp, column: closer.column, wallClip: wallClip,
                            drawsWater: closer.isNear, travel: closer.travel, press: closer.press
                        )
                        .frame(width: closeUp.screen.width + closeUp.maxSlide)
                        .modifier(GardenSlideFollower(closer: closer, withTravel: true))
                    }
                    .overlay {
                        GardenReachFromBelow(scene: scene, closeUp: closeUp, wallClip: wallClip, travel: closer.travel)
                    }
                    .opacity(closer.shelfOpacity)
                    .accessibilityHidden(true)
                Color.clear
                    .contentShape(Rectangle())
                    .modifier(GardenFingerTouch(
                        onMove: { closer.touch(at: $0, velocity: $1, on: scene) },
                        onLift: { closer.lift(velocity: $0, on: scene) }
                    ))
                    .simultaneousGesture(
                        MagnifyGesture()
                            .onChanged { closer.pinch($0.magnification) }
                            .onEnded { closer.endPinch($0.magnification, on: scene) }
                    )
                    .accessibilityHidden(true)
                ZStack { labels(of: closeUp) }
                    .modifier(GardenSlideFollower(closer: closer, withTravel: false))
                chrome(of: closeUp)
            }
            .environment(\.layoutDirection, .leftToRight)
            .allowsHitTesting(closer.isNear)
            .accessibilityHidden(!closer.isNear)
            .accessibilityAction(.escape) { closer.stepBack(on: scene) }
        }
    }

    private func chrome(of closeUp: GardenCloseUp) -> some View {
        VStack(spacing: 0) {
            if showsHeader {
                header(of: closeUp)
                    .modifier(arrival(0))
            }
            Spacer(minLength: 0)
            dots(of: closeUp)
                .frame(height: GardenCloseUp.dotsHeight)
                .modifier(arrival(2))
            tray
                .frame(height: GardenCloseUp.trayHeight)
                .modifier(arrival(3))
        }
        .padding(.bottom, GardenCloseUp.bottomInset)
    }

    private func header(of closeUp: GardenCloseUp) -> some View {
        HStack(spacing: 12) {
            Button {
                closer.stepBack(on: scene)
            } label: {
                PillieIcon(.chevronLeft, size: 16)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(PillieTheme.cardWhite).shadow(color: .black.opacity(0.05), radius: 5, y: 4))
                    .overlay(Circle().strokeBorder(PillieTheme.listLine, lineWidth: 1))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PillieLocalization.string("global.action.back", locale: locale))
            .accessibilityIdentifier("gardenCloserBack")
            VStack(alignment: .leading, spacing: 0) {
                Text(GardenCopy.formatted("garden.closer.title", locale: locale, arguments: closeUp.shelf + 1))
                    .font(.pillie(26, weight: .extraBold))
                    .pillieTracking(26 * -0.02)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("gardenCloserTitle")
                GardenCloserHint(scene: scene, hasDeadPlant: (0..<Garden.potsPerShelf).contains { garden.plants[closeUp.pot(column: $0)]?.isDead == true })
                    .lineLimit(dynamicTypeSize > .large ? 2 : 1)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            GardenSeedChip(seeds: garden.seeds)
        }
        .padding(.leading, 16)
        .padding(.trailing, PillieTheme.screenHorizontalPadding)
        .padding(.top, 6)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// A white pill under each planted pot: its name, then its stage, or how dry it is. VoiceOver
    /// finds every pot, an empty one where it stands, with what can be done to it.
    private func labels(of closeUp: GardenCloseUp) -> some View {
        ForEach(0..<Garden.potsPerShelf, id: \.self) { column in
            let pot = closeUp.pot(column: column)
            let actions = GardenPotAction.offered(for: pot, in: garden, carrying: nil, isUpClose: true)
            if let plant = garden.plants[pot] {
                let state = GardenCopy.state(of: plant, locale: locale)
                HStack(spacing: 5) {
                    Text(GardenCopy.name(of: plant.kind, locale: locale))
                        .font(.pillie(12.5, weight: .bold))
                        .foregroundStyle(PillieTheme.textPrimary)
                    Text(state.word)
                        .font(.pillie(12, weight: .semibold))
                        .foregroundStyle(state.isDry ? Color(hex: "B4553F") : PillieTheme.textMuted)
                }
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: GardenCloseUp.labelHeight)
                .background(Capsule().fill(PillieTheme.cardWhite).shadow(color: .black.opacity(0.05), radius: 3, y: 2))
                .overlay(Capsule().strokeBorder(PillieTheme.listLine, lineWidth: 1))
                .fixedSize()
                .dynamicTypeSize(...DynamicTypeSize.large)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(GardenCopy.pot(plant, locale: locale))
                .accessibilityIdentifier("gardenCloserLabel\(column)")
                .accessibilityActions { potActions(actions, on: pot) }
                .modifier(arrival(1))
                .position(closeUp.labelCenter(column: column, slide: 0))
                .allowsHitTesting(false)
            } else {
                let frame = closeUp.potFrame(column: column, slide: 0)
                Color.clear
                    .frame(width: frame.width, height: frame.height)
                    .accessibilityElement()
                    .accessibilityLabel(GardenCopy.pot(nil, locale: locale))
                    .accessibilityAddTraits(actions.isEmpty ? [] : .isButton)
                    .accessibilityIdentifier("gardenCloserPot\(column)")
                    .accessibilityAction {
                        if let first = actions.first { perform(first, pot) }
                    }
                    .accessibilityActions { potActions(actions, on: pot) }
                    .position(x: frame.midX, y: frame.midY)
                    .allowsHitTesting(false)
            }
        }
    }

    private func potActions(_ actions: [GardenPotAction], on pot: Int) -> some View {
        ForEach(actions, id: \.self) { action in
            Button(GardenCopy.action(action, locale: locale)) { perform(action, pot) }
        }
    }

    /// One dot a pot, the wide one for the pot in the middle (`.cdots`).
    private func dots(of closeUp: GardenCloseUp) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<Garden.potsPerShelf, id: \.self) { column in
                Capsule()
                    .fill(PillieTheme.textPrimary.opacity(column == closer.column ? 1 : 0.18))
                    .frame(width: column == closer.column ? 18 : 7, height: 7)
            }
        }
        .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: closer.calmMotion), value: closer.column)
        .accessibilityElement()
        .accessibilityLabel(GardenCopy.pot(garden.plants[closeUp.pot(column: closer.column)], locale: locale))
        .accessibilityIdentifier("gardenCloserDots")
        .accessibilityValue(Text(verbatim: "\(closer.column + 1)/\(Garden.potsPerShelf)"))
        .accessibilityAdjustableAction { direction in
            closer.show(column: closer.column + (direction == .increment ? 1 : -1))
        }
    }

    private func arrival(_ order: Int) -> GardenArrival {
        GardenArrival(isShown: closer.showsChrome, order: order, isCalm: closer.calmMotion)
    }
}

/// The line under the shelf's name: how to move along it, or what to do with the tool in hand.
private struct GardenCloserHint: View {
    let scene: GardenScene
    let hasDeadPlant: Bool

    @Environment(\.locale) private var locale

    private var key: String {
        if scene.shears != nil { return GardenHint.shearsKey(hasDeadPlant: hasDeadPlant) }
        return scene.can == nil ? "garden.closer.swipe" : "garden.closer.hold_can"
    }

    var body: some View {
        Text(GardenCopy.text(key, locale: locale))
            .font(.pillie(14, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
    }
}

/// What is new up close fades in and rises 10 points on Entrance, 50 ms after the piece before
/// it, starting 160 ms after the shelf sets off. On the way back it fades first, in 120 ms.
private struct GardenArrival: ViewModifier {
    let isShown: Bool
    let order: Int
    let isCalm: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || isCalm ? 0 : 10)
            .animation(animation, value: isShown)
    }

    private var animation: Animation {
        if isCalm { return PillieMotion.animation(for: .standard, accessibilityReduceMotion: true) }
        return isShown
            ? PillieMotion.animation(for: .entrance).delay(0.16 + 0.05 * Double(order))
            : .easeIn(duration: 0.12)
    }
}

/// The shelf on its way between the wall and up close, drawn afresh at every size so it is sharp
/// the whole way. Its place and size come from the two numbers SwiftUI animates; it is drawn slid
/// to its left end, and `GardenSlideFollower` moves it along.
private struct GardenCloserShelf: View, Animatable {
    let scene: GardenScene
    let closeUp: GardenCloseUp
    let column: Int
    let wallClip: CGRect
    let drawsWater: Bool
    var travel: CGFloat
    var press: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(travel, press) }
        set {
            travel = newValue.first
            press = newValue.second
        }
    }

    var body: some View {
        let camera = closeUp.camera(travel: travel, press: press, slide: 0, column: column, wallOrigin: scene.origin)
        // Asynchronous, as the wall is: drawn synchronously, moving plants held it to 30 fps (ENG-309).
        Canvas(rendersAsynchronously: true) { context, _ in
            _ = scene.frame
            // On the wall, as under a finger or a scroll that took over from one, the shelf is
            // part of the wall and never crosses the tray. Once it travels, it is free. It has not
            // moved along yet, so the canvas is where the screen is.
            if travel == 0, !wallClip.isNull { context.clip(to: Path(wallClip)) }
            context.translateBy(x: camera.offset.x, y: camera.offset.y)
            context.scaleBy(x: camera.scale, y: camera.scale)
            GardenSceneView.draw(closeUp.shelf, of: scene, picture: nil, in: &context)
            if drawsWater { PlantPainter.draw(scene.water, in: &context) }
        }
    }
}

/// Moves what it wraps along the shelf up close. Only this reads the slide, so a slide moves the
/// drawing and the labels as they are, and draws nothing again.
private struct GardenSlideFollower: ViewModifier {
    let closer: GardenCloser
    /// The shelf moves by the slide as far as it has come forward. The labels only show up close.
    let withTravel: Bool

    func body(content: Content) -> some View {
        content.modifier(GardenSlideOffset(closer: closer, slide: closer.slide, travel: withTravel ? closer.travel : 1))
    }
}

/// The slide as it is drawn this frame, which trails the finger's slide while it settles.
private struct GardenSlideOffset: ViewModifier, Animatable {
    let closer: GardenCloser
    var slide: CGFloat
    var travel: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(slide, travel) }
        set {
            slide = newValue.first
            travel = newValue.second
        }
    }

    func body(content: Content) -> some View {
        let _ = closer.drawnSlide = slide
        content.offset(x: -slide * travel)
    }
}

/// On the wall a tall plant on the shelf below stands in front of this shelf's board. While this
/// shelf dips under a finger, or settles back, it is drawn over the wall, so the part of that
/// plant above its own row is drawn again over it, and fades as the shelf steps closer.
private struct GardenReachFromBelow: View, Animatable {
    let scene: GardenScene
    let closeUp: GardenCloseUp
    let wallClip: CGRect
    var travel: CGFloat

    var animatableData: CGFloat {
        get { travel }
        set { travel = newValue }
    }

    var body: some View {
        let layout = scene.layout
        let below = closeUp.shelf - 1
        if below >= 0, travel < 1 {
            Canvas(rendersAsynchronously: true) { context, _ in
                _ = scene.frame
                let shown = layout.presence(of: below, atOffset: scene.scrollOffset) * (1 - travel)
                guard shown > 0 else { return }
                if travel == 0, !wallClip.isNull { context.clip(to: Path(wallClip)) }
                context.translateBy(x: scene.origin.x, y: scene.origin.y)
                context.clip(to: Path(CGRect(x: 0, y: layout.rowTop(below) - layout.plantRoom, width: layout.width, height: layout.plantRoom)))
                context.opacity = shown
                context.drawLayer { layer in
                    GardenSceneView.draw(below, of: scene, picture: nil, in: &layer)
                }
            }
            .allowsHitTesting(false)
        }
    }
}

/// A finger landing on the wall, and whether it lifts where it landed. It recognizes alongside
/// the wall's scroll and the brushing finger. Points are in the space of the view it is on.
struct GardenShelfPress: ViewModifier {
    let onDown: (CGPoint) -> Void
    let onCancel: () -> Void
    let onTap: () -> Void

    /// Past this the finger is scrolling or brushing.
    fileprivate static let slop: CGFloat = 10

    @State private var isDown = false
    /// Falls when the touch ends, and also when the system takes it away without an end.
    @GestureState private var isTouching = false

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.gesture(GardenPressRecognizer(onDown: onDown, onCancel: onCancel, onTap: onTap))
        } else {
            content.simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .updating($isTouching) { _, isTouching, _ in isTouching = true }
                    .onChanged { drag in
                        if !isDown, drag.translation == .zero {
                            isDown = true
                            onDown(drag.startLocation)
                        } else if isDown, hypot(drag.translation.width, drag.translation.height) > Self.slop {
                            isDown = false
                            onCancel()
                        }
                    }
                    .onEnded { _ in
                        if isDown { onTap() }
                        isDown = false
                    }
            )
            .onChange(of: isTouching) {
                guard !isTouching else { return }
                // After `onEnded` has had its turn: a touch still down then was taken away.
                DispatchQueue.main.async {
                    guard isDown else { return }
                    isDown = false
                    onCancel()
                }
            }
        }
    }
}

@available(iOS 18.0, *)
private struct GardenPressRecognizer: UIGestureRecognizerRepresentable {
    let onDown: (CGPoint) -> Void
    let onCancel: () -> Void
    let onTap: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = 0
        press.delegate = context.coordinator
        press.cancelsTouchesInView = false
        return press
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let coordinator = context.coordinator
        // On the screen, not in the wall: the wall moves under a finger that scrolls it.
        let point = recognizer.location(in: nil)
        switch recognizer.state {
        case .began:
            coordinator.start = point
            onDown(context.converter.localLocation)
        case .changed:
            guard let start = coordinator.start, hypot(point.x - start.x, point.y - start.y) > GardenShelfPress.slop else { return }
            coordinator.start = nil
            onCancel()
        case .ended:
            if coordinator.start != nil { onTap() }
            coordinator.start = nil
        case .cancelled, .failed:
            if coordinator.start != nil { onCancel() }
            coordinator.start = nil
        default:
            break
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// Where the finger landed, until it moves off.
        var start: CGPoint?

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
