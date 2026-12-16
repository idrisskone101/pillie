import Observation
import os
import QuartzCore
import SwiftUI

/// The living shelves: one rig per planted pot, the water in the air, and the clock that moves them.
///
/// A plant nobody is touching rests as a picture and wakes when a finger, water or a gust reaches
/// it, so a full garden costs about as much as the two or three plants that are moving. With
/// nothing moving the clock stops.
@MainActor
@Observable
final class GardenScene {
    /// Counts simulated frames. The canvas reads it, so each frame redraws.
    private(set) var frame = 0
    private(set) var can: PouringCan?
    private(set) var shears: GardenShears?
    /// The shelf under Water all's rain, counted from the lowest. Changes once a shelf, not once a frame.
    private(set) var rainingShelf: Int?
    /// How far the cut lines at the base of each plant have faded in, from 0 to 1. They show while
    /// the shears are up.
    @ObservationIgnored private(set) var cutLines: CGFloat = 0

    @ObservationIgnored private(set) var layout = GardenLayout.empty
    @ObservationIgnored private(set) var pots: [Int: Pot] = [:]
    /// Rigs built ahead by `prepare` for plants a later `adopt` brings, so that adopt builds nothing.
    @ObservationIgnored private var ready: [Int: PlantRig] = [:]
    /// One open shelf with its pots, drawn once per layout. Every open shelf looks the same.
    @ObservationIgnored private(set) var shelfPicture: Pot.Still?
    /// The scene's top-left corner in the screen's space. It moves when the wall scrolls. A view
    /// that reads it is drawn again on every frame of a scroll.
    var origin: CGPoint = .zero
    /// How far the wall is scrolled down from its top. The canvas draws the shelves by it.
    @ObservationIgnored private(set) var scrollOffset: CGFloat = 0
    @ObservationIgnored private var scrolledAt: CFTimeInterval = 0
    @ObservationIgnored private var nearestStop: CGFloat = 0
    /// The shelves wholly on screen. A gust only crosses one of these.
    @ObservationIgnored var shelvesInView: Range<Int> = 0..<0
    /// A time-lapse: plants grow toward their stage this many times faster than after a drink,
    /// and the wall is drawn on every `drawEvery`th frame while the plants still move on each.
    @ObservationIgnored var timeLapse: (pace: Double, drawEvery: Int) = (1, 1)
    @ObservationIgnored private var ticks = 0
    /// The shelf she has stepped closer to, and how much larger it is drawn there. Its plants
    /// rest as pictures that much sharper, and the wind keeps to it.
    @ObservationIgnored private(set) var near: (shelf: Int, scale: CGFloat)?
    let water = GardenWater()
    /// Pots that took a watering: one that soaked up enough, or a shelf the rain has passed. The
    /// owner waters those that can still take it and answers with each plant that drank, as it now stands.
    @ObservationIgnored var onWatered: ([Int], GardenPour) -> [Int: GardenPlant] = { _, _ in [:] }

    @ObservationIgnored private var displayScale: CGFloat = 3
    @ObservationIgnored private var calmMotion = false
    @ObservationIgnored private var finger: Finger?
    @ObservationIgnored private var gust: Gust?
    @ObservationIgnored private var rain: GardenRain?
    @ObservationIgnored private var nextGust: TimeInterval = 2.5
    @ObservationIgnored private var time: TimeInterval = 0
    /// The marks on the pots are still turning or fading until then, so the clock keeps running.
    @ObservationIgnored private var marksMoveUntil: TimeInterval = 0
    @ObservationIgnored private var random = SystemRandomNumberGenerator()
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var gustTimer: Task<Void, Never>?
    let feedback = GardenFeedback()

    final class Pot {
        /// Built afresh when calm motion brings a drink straight to rest.
        var rig: PlantRig
        var placement: RigPlacement
        var still: Still?
        /// With calm motion, the picture before a change, fading out as the plant fades in.
        var fade: Fade?
        var calmFor: TimeInterval = 0
        var soakCooldown: TimeInterval = 0
        /// The plant's last water as the scene last saw it. A new one grows back what was cut.
        var watered: GardenPlant.Watering?
        /// Whether it still waits for the water in the can, for the mark on its pot.
        var thirst: GardenThirst?
        /// When it took the water, on the scene's clock, so the mark can turn. Nil for a plant
        /// that had drunk before the scene saw it.
        var drankAt: TimeInterval?

        struct Still {
            let image: Image
            let frame: CGRect
            /// How much larger than the wall this picture can be shown and stay sharp.
            var detail: CGFloat = 1
        }

        struct Fade {
            let from: Still
            /// How far through the fade, 0 to 1.
            var progress: Double = 0

            /// The plant's opacity now, on Reduce Motion's standard ease in and out.
            var shown: Double { progress * progress * (3 - 2 * progress) }
        }

        init(rig: PlantRig, placement: RigPlacement) {
            self.rig = rig
            self.placement = placement
        }
    }

    private struct Finger {
        var point: CGPoint
        var velocity: CGVector
        /// Touched down since the last frame, so a plant under it takes hold of it.
        var landed: Bool
        /// Moved since the last frame. A plant under a finger that rests settles back into a picture.
        var moved = true
    }

    /// A breath of wind crossing one shelf.
    private struct Gust {
        let shelf: Int
        let start: TimeInterval
        static let duration: TimeInterval = 3.2

        func strength(at x: Double, width: Double, time: TimeInterval) -> Double {
            let progress = (time - start) / Self.duration
            let front = (progress * 1.6 - 0.3) * width
            let distance = (x - front) / (width * 0.28)
            return exp(-distance * distance) * sin(.pi * min(1, max(0, progress)))
        }
    }

    // MARK: - State in

    var isCalm: Bool { calmMotion }

    func configure(displayScale: CGFloat, calmMotion: Bool) {
        self.displayScale = displayScale
        self.calmMotion = calmMotion
    }

    /// Takes the garden as it stands. A plant whose stage changed while nobody watched is shown
    /// already there: the garden never replays what was missed. `only` keeps it to some shelves,
    /// for a picture of part of the wall that draws its boards afresh.
    func adopt(_ garden: Garden, layout: GardenLayout, only shelves: Range<Int>? = nil) {
        let moved = layout != self.layout
        self.layout = layout
        guard layout.width > 0, let parts = loadedParts() else { return }
        if shelves == nil, moved || shelfPicture == nil { shelfPicture = pictureOfShelf() }
        for pot in pots.keys where garden.plants[pot] == nil { pots[pot] = nil }
        for (index, plant) in garden.plants where shelves?.contains(index / Garden.potsPerShelf) ?? true {
            guard PlantRecipe.all[plant.kind] != nil else { continue }
            let placement = placement(for: index)
            if let pot = pots[index], pot.rig.kind == plant.kind {
                if moved {
                    pot.placement = placement
                    pot.still = nil
                }
                if plant.watered != pot.watered {
                    pot.watered = plant.watered
                    if plant.watered != nil {
                        pot.rig.regrow()
                        pot.still = nil
                    }
                }
                let thirst = garden.thirst(of: index)
                if pot.thirst == .waiting, thirst == .watered {
                    pot.drankAt = time
                    marksMoveUntil = time + GardenWaterMark.turn + GardenWaterMark.linger + GardenWaterMark.fade
                }
                pot.thirst = thirst
                if pot.rig.growthTarget != plant.growth || pot.rig.drynessTarget != plant.dryness {
                    pot.rig.settle(growth: plant.growth, dryness: plant.dryness)
                    pot.still = nil
                }
            } else {
                do {
                    let built = ready.removeValue(forKey: index).flatMap { $0.kind == plant.kind ? $0 : nil }
                    let rig = try built ?? PlantRig(kind: plant.kind, parts: parts, growth: plant.growth, dryness: plant.dryness)
                    if rig.growthTarget != plant.growth || rig.drynessTarget != plant.dryness {
                        rig.settle(growth: plant.growth, dryness: plant.dryness)
                    }
                    rig.crumbSeed = 117 + Double(index) * 31
                    let pot = Pot(rig: rig, placement: placement)
                    pot.watered = plant.watered
                    pot.thirst = garden.thirst(of: index)
                    pots[index] = pot
                } catch {
                    Self.log.error("No rig for \(plant.kind.rawValue, privacy: .public): \(String(describing: error), privacy: .public)")
                }
            }
        }
        wake()
    }

    /// Builds now the rig a later `adopt` will want for `plant` in `pot`, at the plant's stage then,
    /// so a screen that knows what is coming spends the building while it is idle.
    func prepare(_ plant: GardenPlant, in pot: Int) {
        guard pots[pot] == nil, ready[pot]?.kind != plant.kind, PlantRecipe.all[plant.kind] != nil, let parts = loadedParts() else { return }
        do {
            ready[pot] = try PlantRig(kind: plant.kind, parts: parts, growth: plant.growth, dryness: plant.dryness)
        } catch {
            Self.log.error("No rig for \(plant.kind.rawValue, privacy: .public): \(String(describing: error), privacy: .public)")
        }
    }

    /// Sets each plant easing toward where `garden` has it, as a drink does. Called before the
    /// garden is adopted, so a change no water made, a bought can, shows instead of jumping.
    func ease(to garden: Garden) {
        for (index, plant) in garden.plants {
            guard let pot = pots[index], pot.rig.kind == plant.kind else { continue }
            guard !calmMotion else {
                // A fresh rig has no cuts, so only a plant the can changed is built again.
                if plant.growth != pot.rig.growthTarget || plant.dryness != pot.rig.drynessTarget {
                    crossFade(index, pot, toGrowth: plant.growth, dryness: plant.dryness)
                }
                continue
            }
            // A plant already heading there stays the picture it is.
            guard plant.growth != pot.rig.growthTarget || plant.dryness != pot.rig.drynessTarget else { continue }
            pot.rig.growthTarget = plant.growth
            pot.rig.drynessTarget = plant.dryness
            pot.still = nil
        }
        wake()
    }

    /// Steps closer to a shelf, or back to the wall with nil.
    func look(at near: (shelf: Int, scale: CGFloat)?) {
        self.near = near
        gust = nil
        wake()
    }

    private func detail(of pot: Int) -> CGFloat {
        guard let near, near.shelf == pot / Garden.potsPerShelf else { return 1 }
        return near.scale
    }

    // MARK: - Clock

    func start() {
        guard link == nil else { return }
        // A pane torn down while it shows (the garden hidden) never gets to call `stop`.
        let link = CADisplayLink(target: DisplayLinkTarget { [weak self] link in
            guard let self else { return link.invalidate() }
            tick(link)
        }, selector: #selector(DisplayLinkTarget.tick))
        // The prototype's push, drag and landing numbers are per 60 Hz frame, so the garden runs at 60.
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        endRain()
        link?.invalidate()
        link = nil
        gustTimer?.cancel()
        gustTimer = nil
        finger = nil
        can = nil
        shears = nil
        cutLines = 0
    }

    private func wake() {
        gustTimer?.cancel()
        gustTimer = nil
        link?.isPaused = false
    }

    private func tick(_ link: CADisplayLink) {
        let dt = min(1.0 / 30, max(1.0 / 60, link.targetTimestamp - link.timestamp))
        time += dt
        let isFading = fadeOn(dt)
        fall(dt)
        pour(dt)
        blow()
        fadeCutLines(dt)
        var awake: [(index: Int, pot: Pot)] = []
        var isSharpening = false
        for (index, pot) in pots {
            let wind = gust.map { $0.shelf == index / Garden.potsPerShelf ? $0.strength(at: pot.placement.soil.x, width: Double(layout.width), time: time) : 0 } ?? 0
            let tip = fingertip(over: pot)
            let rained = isRainedOn(pot, shelf: index / Garden.potsPerShelf)
            // A finger that rests, or holds and brushes nothing, leaves the plant a picture.
            let felt = finger?.moved == true && tip.map(pot.rig.feels) == true
            if let still = pot.still, !felt, !rained, wind < 0.02 {
                // One picture a frame, so stepping closer never draws five plants in one frame.
                if still.detail != detail(of: index), !isSharpening {
                    isSharpening = true
                    pot.still = picture(of: pot, detail: detail(of: index))
                }
                continue
            }
            pot.still = nil
            if pot.rig.step(dt: dt, time: time, wind: wind, finger: tip, floor: pot.placement.floor, pace: timeLapse.pace) {
                feedback.brush()
            }
            soak(index, pot, dt: dt)
            pot.calmFor = pot.rig.isCalm && !felt && !rained && wind < 0.02 ? pot.calmFor + dt : 0
            awake.append((index, pot))
        }
        finger?.landed = false
        finger?.moved = false
        let shelves = (0..<layout.shelves).map { Double(layout.surfaceY(shelf: $0)) + 3 }
        let plants = pots.map { GardenWater.Plant(rig: $0.value.rig, at: $0.value.placement, shelf: $0.key / Garden.potsPerShelf) }
        feedback.patter(water.step(dt: dt, plants: plants, shelves: shelves).landings, over: dt)
        for (index, pot) in awake {
            pot.rig.pose()
            if pot.calmFor > 0.4, pot.rig.loose.isEmpty { pot.still = picture(of: pot, detail: detail(of: index)) }
        }
        let isStill = awake.allSatisfy({ $0.pot.still != nil }) && !isSharpening && !isFading && water.drops.isEmpty && water.specks.isEmpty && can == nil && gust == nil && rain == nil && time >= marksMoveUntil && cutLines == cutLinesTarget
        ticks &+= 1
        // The frame the wall comes to rest on is always drawn, or it would rest on an older one.
        if isStill || ticks % max(timeLapse.drawEvery, 1) == 0 { frame &+= 1 }
        if isStill { rest() }
    }

    /// Stops the clock until the next gust is due.
    private func rest() {
        link?.isPaused = true
        guard !calmMotion, gustTimer == nil else { return }
        let wait = max(0.5, nextGust - time)
        gustTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, let self else { return }
            self.time = max(self.time, self.nextGust)
            self.wake()
        }
    }

    private func blow() {
        if let gust, time - gust.start > Gust.duration {
            self.gust = nil
            nextGust = time + .random(in: 5...9, using: &random)
        }
        guard gust == nil, !calmMotion, time >= nextGust, !pots.isEmpty else { return }
        guard CACurrentMediaTime() - scrolledAt > 1 else {
            nextGust = time + 1
            return
        }
        let shelves = Set(pots.keys.map { $0 / Garden.potsPerShelf }).filter { openShelves.contains($0) }
        guard let shelf = shelves.randomElement(using: &random) else {
            nextGust = time + .random(in: 5...9, using: &random)
            return
        }
        gust = Gust(shelf: shelf, start: time)
    }

    /// The shelves she can see whole: the one up close, or those wholly on the wall.
    private var openShelves: Range<Int> {
        near.map { $0.shelf..<$0.shelf + 1 } ?? shelvesInView
    }

    /// The wind drops while the wall scrolls and for a second after, so a scroll moves pictures
    /// at rest and no plant is drawn afresh under it.
    /// The wall moved a moment ago, so a touch now is one that stops it.
    var isScrolling: Bool { CACurrentMediaTime() - scrolledAt < 0.15 }

    /// A wall already moving that passes halfway to another stop has brought another shelf into
    /// view. A jump from rest, as when the wall first opens at its foot, is not a step.
    func scrolled(to offset: CGFloat) {
        guard abs(offset - scrollOffset) > 0.5 else { return }
        let stop = layout.nearestStop(to: offset)
        if stop != nearestStop, isScrolling {
            feedback.shelfStep()
            Self.log.debug("shelf tick at \(stop, privacy: .public)")
        }
        nearestStop = stop
        scrollOffset = offset
        scrolledAt = CACurrentMediaTime()
        gust = nil
        frame &+= 1
    }

    // MARK: - Finger

    func touch(at point: CGPoint, velocity: CGVector) {
        if finger == nil { feedback.prepare() }
        finger = Finger(point: point, velocity: velocity, landed: finger?.landed ?? true)
        wake()
    }

    func liftFinger() {
        finger = nil
        // A plant left as a picture never steps without the finger, so it lets go here, and one it bent swings back.
        var bent = false
        for pot in pots.values where pot.rig.lift() {
            pot.still = nil
            pot.calmFor = 0
            bent = true
        }
        if bent { wake() }
    }

    /// A finger landing on this point would take hold of a plant, not brush past one.
    func takesHold(at point: CGPoint) -> Bool {
        let landing = Finger(point: point, velocity: .zero, landed: true)
        return pots.values.contains { pot in
            guard let tip = fingertip(landing, over: pot), case .holding = pot.rig.grab(tip) else { return false }
            return true
        }
    }

    /// The shelf up close slid under a finger: the wind drops, as it does while the wall scrolls.
    func slid() {
        scrolledAt = CACurrentMediaTime()
        gust = nil
    }

    private func fingertip(over pot: Pot) -> RigFinger? {
        finger.flatMap { fingertip($0, over: pot) }
    }

    private func fingertip(_ finger: Finger, over pot: Pot) -> RigFinger? {
        guard reaches(finger.point, pot) else { return nil }
        let scale = pot.placement.scale
        return RigFinger(
            position: pot.placement.rigPoint(Vec2(x: Double(finger.point.x), y: Double(finger.point.y))),
            velocity: Vec2(x: Double(finger.velocity.dx) / scale, y: Double(finger.velocity.dy) / scale),
            radius: Self.fingerRadius / scale,
            landed: finger.landed
        )
    }

    /// A point among the pot's leaves, or close enough to reach them.
    private func reaches(_ point: CGPoint, _ pot: Pot) -> Bool {
        let soil = pot.placement.soil
        return abs(Double(point.x) - soil.x) < Double(layout.potSize.width) * 1.6
            && abs(Double(point.y) - soil.y) < Double(layout.rowHeight) * 1.2
    }

    /// Water meant for this pot's shelf is falling in its column.
    private func isRainedOn(_ pot: Pot, shelf: Int) -> Bool {
        let soil = pot.placement.soil
        let reach = pot.placement.potWidth * 1.4
        return water.drops.contains {
            $0.shelf == shelf && abs($0.position.x - soil.x) < reach && $0.position.y < pot.placement.shelfY + 4
        }
    }

    /// A fingertip is wider than this, but at shelf size a true-width one would flatten the plant.
    private static let fingerRadius = 9.0

    // MARK: - Water

    /// `width` is the can's in the scene. Up close the scene is drawn larger, and the can with it.
    func liftCan(at point: CGPoint, hasWater: Bool, width: CGFloat) {
        guard shears == nil else { return }
        can = PouringCan(point: point, hasWater: hasWater, width: width, shelf: aim(at: point))
        feedback.prepare()
        feedback.lift()
        wake()
    }

    func moveCan(to point: CGPoint, velocity: CGVector) {
        can?.point = point
        can?.velocity = Vec2(x: Double(velocity.dx), y: Double(velocity.dy))
        can?.shelf = aim(at: point)
    }

    /// The shelf a can held at `point` waters: the one up close, or the one her finger is on.
    private func aim(at point: CGPoint) -> Int {
        near?.shelf ?? layout.shelf(pouredOnAt: point.y)
    }

    func dropCan() {
        can = nil
    }

    /// Water all: rain passes down the open shelves, the top one first. With calm motion, or the
    /// clock stopped, every plant drinks at once.
    func startRain() {
        guard rain == nil, can == nil, shears == nil else { return }
        feedback.prepare()
        feedback.rainStarts()
        let next = GardenRain(shelves: layout.shelves)
        guard !calmMotion, link != nil else {
            waterPots(next.remaining.flatMap(Self.potIndices(on:)), by: .rain)
            wake()
            return
        }
        rain = next
        rainingShelf = next.shelf
        wake()
    }

    /// VoiceOver's Water on one pot: it drinks as if the can had soaked it, with the same feedback.
    /// False while another tool is at work.
    func water(_ pot: Int) -> Bool {
        guard rain == nil, can == nil, shears == nil else { return false }
        if let drink = waterPots([pot], by: .can).first { feedback.drank(drink) }
        wake()
        return true
    }

    /// VoiceOver's Trim: one cut, as a stroke of the shears would make, through the highest leaf
    /// that can still be cut, else a stalk. False when there was nothing to cut.
    func trim(_ pot: Int) -> Bool {
        guard rain == nil, can == nil, shears == nil, let living = pots[pot] else { return false }
        let rig = living.rig
        let before = calmMotion ? picture(before: pot, living) : nil
        guard Self.trimPoints(of: rig).contains(where: { rig.cut(near: $0, reach: 2) }) else { return false }
        feedback.prepareSnip()
        feedback.snip()
        guard calmMotion else {
            living.still = nil
            wake()
            return true
        }
        // What was cut is simply gone, and the plant stands as it will once it settles.
        rig.loose.removeAll()
        rig.relax()
        rig.pose(falling: false)
        startFade(pot, living, from: before)
        return true
    }

    /// The middle of every leaf, highest first, then the middle of every stalk.
    private static func trimPoints(of rig: PlantRig) -> [Vec2] {
        func middle(_ samples: [Double]) -> Vec2? {
            let count = samples.count / 3
            guard count > 1 else { return nil }
            return Vec2(x: samples[count / 2 * 3], y: samples[count / 2 * 3 + 1])
        }
        var leaves: [Vec2] = []
        var stalks: [Vec2] = []
        for item in rig.items {
            switch item {
            case .leaf(let leaf): if let point = middle(leaf.spine) { leaves.append(point) }
            case .tube(let tube): if let point = middle(tube.samples) { stalks.append(point) }
            case .rigid, .cup: break
            }
        }
        return leaves.sorted { $0.y < $1.y } + stalks.sorted { $0.y < $1.y }
    }

    /// Every plant on a shelf whose turn ended drinks, whatever the drops did.
    private func fall(_ dt: TimeInterval) {
        guard var rain else { return }
        let finished = rain.advance(by: dt)
        self.rain = rain.shelf == nil ? nil : rain
        if rainingShelf != rain.shelf { rainingShelf = rain.shelf }
        waterPots(finished.flatMap(Self.potIndices(on:)), by: .rain)
        if let shelf = rain.shelf { rainDrops(on: shelf) }
    }

    /// The scene stopped mid-rain: the shelves still waiting drink at once.
    private func endRain() {
        guard let rain else { return }
        self.rain = nil
        rainingShelf = nil
        waterPots(rain.remaining.flatMap(Self.potIndices(on:)), by: .rain)
    }

    private func rainDrops(on shelf: Int) {
        for index in Self.potIndices(on: shelf) {
            guard let pot = pots[index] else { continue }
            let soil = pot.placement.soil
            let top = soil.y - 66 * Double(layout.unit)
            for _ in 0..<2 {
                water.emit(
                    at: Vec2(
                        x: soil.x + Double.random(in: -0.3...0.3, using: &random) * pot.placement.potWidth,
                        y: top + Double.random(in: 0...6, using: &random)
                    ),
                    velocity: Vec2(x: Double.random(in: -6...6, using: &random), y: Double.random(in: 40...90, using: &random)),
                    radius: Double.random(in: 1.5...2.3, using: &random),
                    shelf: shelf
                )
            }
        }
    }

    private static func potIndices(on shelf: Int) -> [Int] {
        Array(shelf * Garden.potsPerShelf..<(shelf + 1) * Garden.potsPerShelf)
    }

    private func pour(_ dt: TimeInterval) {
        can?.pour(dt, into: water, using: &random)
    }

    /// The mark on a pot's face: a drop that fills while a plant waits for its water, then a tick.
    /// The ticks stay while any plant still waits, so a half-watered wall reads at a glance, and
    /// leave a moment after the last plant has drunk.
    func waterMark(of index: Int) -> GardenWaterMark? {
        guard let pot = pots[index], let thirst = pot.thirst else { return nil }
        switch thirst {
        case .waiting:
            return .waiting(filled: min(1, pot.rig.water))
        case .watered:
            let since = pot.drankAt.map { time - $0 }
            if pots.values.contains(where: { $0.thirst == .waiting }) { return .watered(since: since, leaving: 0) }
            guard let lastDrink = pots.values.compactMap(\.drankAt).max() else { return nil }
            let leaving = (time - lastDrink - GardenWaterMark.turn - GardenWaterMark.linger) / GardenWaterMark.fade
            return leaving < 1 ? .watered(since: since, leaving: max(0, leaving)) : nil
        }
    }

    private func soak(_ index: Int, _ pot: Pot, dt: TimeInterval) {
        pot.soakCooldown = max(0, pot.soakCooldown - dt)
        guard pot.rig.water >= 1, pot.soakCooldown <= 0 else { return }
        pot.rig.water = 0
        pot.soakCooldown = 1.1
        // With calm motion `waterPots` fades the cuts back in.
        if !calmMotion { pot.rig.regrow() }
        if let drink = waterPots([index], by: .can).first { feedback.drank(drink) }
    }

    /// Hands pots to the owner to water, and sets each plant that drank growing toward where it
    /// now stands, so it never jumps.
    @discardableResult
    private func waterPots(_ indices: [Int], by pour: GardenPour) -> [GardenFeedback.Drink] {
        guard !indices.isEmpty else { return [] }
        var drinks: [GardenFeedback.Drink] = []
        for index in indices {
            guard let pot = pots[index], pot.rig.hasCuts else { continue }
            guard !calmMotion else {
                crossFade(index, pot, toGrowth: pot.rig.growthTarget, dryness: pot.rig.drynessTarget)
                continue
            }
            pot.rig.regrow()
            pot.still = nil
        }
        for (index, plant) in onWatered(indices, pour) {
            guard let pot = pots[index] else { continue }
            if let drink = Self.drink(from: pot.rig, to: plant) { drinks.append(drink) }
            guard !calmMotion else {
                crossFade(index, pot, toGrowth: plant.growth, dryness: plant.dryness)
                continue
            }
            pot.rig.growthTarget = plant.growth
            pot.rig.drynessTarget = plant.dryness
            pot.still = nil
        }
        return drinks
    }

    // MARK: - Calm motion

    /// How long a change takes to cross-fade with calm motion (`docs/design/MOTION.md`, rule 8).
    private static let fadeDuration = PillieMotion.profile(for: .standard, accessibilityReduceMotion: true).duration

    /// With calm motion a plant does not grow, perk up or grow back on screen. It is built afresh,
    /// at rest where the drink leaves it, and fades in over the picture of it before.
    private func crossFade(_ index: Int, _ pot: Pot, toGrowth growth: Double, dryness: Double) {
        guard let parts = loadedParts() else { return }
        do {
            let rig = try PlantRig(kind: pot.rig.kind, parts: parts, growth: growth, dryness: dryness)
            rig.crumbSeed = pot.rig.crumbSeed
            let before = picture(before: index, pot)
            pot.rig = rig
            startFade(index, pot, from: before)
        } catch {
            Self.log.error("No rig for \(pot.rig.kind.rawValue, privacy: .public): \(String(describing: error), privacy: .public)")
        }
    }

    /// The pot as it looks now. A fade already under way keeps the picture it started from.
    private func picture(before index: Int, _ pot: Pot) -> Pot.Still? {
        pot.fade?.from ?? pot.still ?? picture(of: pot, detail: detail(of: index))
    }

    /// The changed plant rests as a picture and fades in over `before`.
    private func startFade(_ index: Int, _ pot: Pot, from before: Pot.Still?) {
        pot.still = picture(of: pot, detail: detail(of: index))
        pot.fade = before.map { Pot.Fade(from: $0) }
        wake()
    }

    /// Moves every fade on. True while one is still showing.
    private func fadeOn(_ dt: TimeInterval) -> Bool {
        var isFading = false
        for pot in pots.values {
            guard var fade = pot.fade else { continue }
            fade.progress += dt / Self.fadeDuration
            pot.fade = fade.progress < 1 ? fade : nil
            isFading = isFading || pot.fade != nil
        }
        return isFading
    }

    private static func drink(from rig: PlantRig, to plant: GardenPlant) -> GardenFeedback.Drink? {
        if plant.dryness < rig.drynessTarget { return .perkedUp }
        guard plant.growth > rig.growthTarget else { return nil }
        return plant.stage == .grown ? .bloomed : .grew
    }

    // MARK: - Shears

    /// One tool at a time: no shears while the can is up or rain is falling.
    func liftShears(at blade: CGPoint) {
        guard can == nil, rain == nil else { return }
        shears = GardenShears(blade: blade, leash: GardenShears.leashOnScreen / (near?.scale ?? 1))
        feedback.prepare()
        feedback.prepareSnip()
        feedback.lift()
        wake()
    }

    /// Moves the blade, and cuts what it crossed on the way. A cut at the soil is only reported:
    /// what it does to the pot is the owner's call.
    func moveShears(to blade: CGPoint, velocity: CGVector) -> GardenCut? {
        guard var shears else { return nil }
        let from = shears.blade
        shears.move(to: blade)
        shears.swipe = velocity.dx
        let cut = cutAcross(from: from, to: blade, swipe: velocity.dx, sweeps: shears.isSweeping)
        if case .trimmed = cut {
            shears.snips += 1
            feedback.snip()
            wake()
        }
        self.shears = shears
        return cut
    }

    func dropShears() {
        guard shears != nil else { return }
        shears = nil
        wake()
    }

    private var cutLinesTarget: CGFloat { shears == nil ? 0 : 1 }

    /// Quick, 160 ms, linear. With calm motion they are simply there.
    private func fadeCutLines(_ dt: TimeInterval) {
        let target = cutLinesTarget
        guard !calmMotion else {
            cutLines = target
            return
        }
        let step = CGFloat(dt / 0.16)
        cutLines = target > cutLines ? min(target, cutLines + step) : max(target, cutLines - step)
    }

    /// A resting plant is cut too: its rig still holds the pose its picture shows. Shelves out of
    /// sight are never cut. A cut at the soil goes before any trim the same move makes.
    private func cutAcross(from a: CGPoint, to b: CGPoint, swipe: CGFloat, sweeps: Bool) -> GardenCut? {
        guard a != b else { return nil }
        let open = openShelves
        let strokes = pots
            .filter { open.contains($0.key / Garden.potsPerShelf) && (reaches(a, $0.value) || reaches(b, $0.value)) }
            .sorted { $0.key < $1.key }
            .compactMap { entry -> (index: Int, pot: Pot, stroke: GardenShears.Stroke)? in
                let placement = entry.value.placement
                let soil = CGPoint(x: placement.soil.x, y: placement.soil.y)
                return GardenShears.stroke(from: a, to: b, sweeps: sweeps, soil: soil, plantScale: placement.scale, potWidth: placement.potWidth)
                    .map { (entry.key, entry.value, $0) }
            }
        if let soil = strokes.first(where: { $0.stroke == .atSoil }) { return .atSoil(pot: soil.index) }
        for (index, pot, stroke) in strokes {
            guard case .trims(let from, let to) = stroke else { continue }
            let placement = pot.placement
            let rigFrom = placement.rigPoint(Vec2(x: Double(from.x), y: Double(from.y)))
            let rigTo = placement.rigPoint(Vec2(x: Double(to.x), y: Double(to.y)))
            guard pot.rig.cut(from: rigFrom, to: rigTo, swipe: Double(swipe) / placement.scale) else { continue }
            pot.still = nil
            return .trimmed(pot: index)
        }
        return nil
    }

    // MARK: - Pictures

    private func placement(for pot: Int) -> RigPlacement {
        let soil = layout.soilPoint(pot)
        return RigPlacement(
            soil: Vec2(x: Double(soil.x), y: Double(soil.y)),
            scale: Double(layout.plantScale),
            potWidth: Double(layout.potSize.width),
            shelfY: Double(layout.surfaceY(shelf: pot / Garden.potsPerShelf))
        )
    }

    /// The reach of the tallest, widest plant around its soil point, in rig units.
    private static let plantBox = CGRect(x: -190, y: -300, width: 380, height: 340)

    private func picture(of pot: Pot, detail: CGFloat) -> Pot.Still? {
        let scale = pot.placement.scale
        let box = Self.plantBox.applying(CGAffineTransform(scaleX: scale, y: scale))
        var local = pot.placement
        local.soil = Vec2(x: Double(-box.minX), y: Double(-box.minY))
        let rig = pot.rig
        let renderer = ImageRenderer(
            content: Canvas { context, _ in PlantPainter.draw(rig, at: local, in: &context) }
                .frame(width: box.width, height: box.height)
        )
        renderer.scale = displayScale * detail
        guard let image = renderer.cgImage else {
            Self.log.error("No picture of the resting plant in a pot at x \(pot.placement.soil.x)")
            pot.calmFor = -5
            return nil
        }
        return Pot.Still(
            image: Image(decorative: image, scale: displayScale * detail),
            frame: box.offsetBy(dx: pot.placement.soil.x, dy: pot.placement.soil.y),
            detail: detail
        )
    }

    private func pictureOfShelf() -> Pot.Still? {
        let layout = layout
        let box = CGRect(x: 0, y: layout.rowTop(0), width: layout.width, height: layout.rowHeight + GardenLayout.below * layout.unit)
        let renderer = ImageRenderer(
            content: Canvas { context, _ in
                context.translateBy(x: 0, y: -box.minY)
                GardenShelfPainter.drawRow(0, of: layout, in: &context)
            }
            .frame(width: box.width, height: box.height)
        )
        renderer.scale = displayScale
        guard let image = renderer.cgImage else {
            Self.log.error("No picture of a shelf \(box.width) wide")
            return nil
        }
        return Pot.Still(image: Image(decorative: image, scale: displayScale), frame: box)
    }

    private func loadedParts() -> PlantParts? {
        do {
            return try PlantParts.bundled()
        } catch {
            Self.log.error("Garden parts did not open: \(String(describing: error), privacy: .public)")
            // Every adopt asks again, and the shipped file stays broken for the whole launch.
            if !Self.reportedPartsFailure {
                Self.reportedPartsFailure = true
                ProductAnalyticsTelemetry.live.trackError(.garden, error: error, context: ["operation": "parts"])
            }
            return nil
        }
    }

    private static let log = Logger(subsystem: "com.idrisskone.pillie", category: "garden")
    private static var reportedPartsFailure = false
}

private final class DisplayLinkTarget: NSObject {
    private let onTick: (CADisplayLink) -> Void

    init(onTick: @escaping (CADisplayLink) -> Void) {
        self.onTick = onTick
    }

    @objc func tick(_ link: CADisplayLink) {
        onTick(link)
    }
}
