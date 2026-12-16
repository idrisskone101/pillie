import Foundation
import Testing

@testable import Pillie

/// Expected numbers come from the prototype engine (`scripts/garden-rig/js-reference.mjs`, float64 build).
/// `scripts/garden-rig/run.sh` checks the whole matrix; these pin a few so a Mac test run catches drift too.
@MainActor
struct PlantRigTests {
    private func parts() throws -> PlantParts {
        try PlantParts.bundled()
    }

    private func expectNear(_ value: Double, _ expected: Double, _ tolerance: Double = 0.01,
                            sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(abs(value - expected) <= tolerance, "\(value) is not \(expected)", sourceLocation: sourceLocation)
    }

    @Test func everyDrawnPlantFindsItsPartsAtEveryStageAndCondition() throws {
        let parts = try parts()
        #expect(PlantRecipe.drawn.prefix(4) == [.daisy, .tulip, .daffodil, .sunflower])
        #expect(PlantRecipe.drawn.count == 72)
        #expect(PlantRecipe.drawn.contains(.crocus) && PlantRecipe.drawn.contains(.dill))
        for kind in PlantRecipe.drawn {
            for stage in 0...4 {
                for dryness in 0...4 {
                    let rig = try PlantRig(kind: kind, parts: parts, growth: Double(stage), dryness: Double(dryness))
                    rig.pose()
                    #expect(stage == 0 || !rig.items.isEmpty, "\(kind) draws nothing at stage \(stage), dryness \(dryness)")
                }
            }
        }
    }

    @Test func theLastBatchDrawsItsTwentyFourPlants() {
        let last: [PlantKind] = [
            .iris, .ranunculus, .anemone, .allium, .lupin, .snapdragon, .fuchsia, .morningglory, .coneflower, .calla,
            .lilyvalley, .chrysanthemum, .zucchini, .broccoli, .cabbage, .potato, .greenbean, .leek, .raspberry, .lemon,
            .coriander, .oregano, .chamomile, .bay,
        ]
        #expect(last.filter { !PlantRecipe.drawn.contains($0) } == [])
    }

    @Test func aPlantNoBatchHasDrawnHasNoRig() throws {
        guard let kind = PlantKind.allCases.first(where: { PlantRecipe.all[$0] == nil }) else { return }
        let parts = try parts()
        #expect(throws: PlantRecipe.NotDrawn(kind: kind)) { try PlantRig(kind: kind, parts: parts, growth: 4, dryness: 0) }
    }

    @Test func aGrownSunflowerStandsWhereThePrototypeDoes() throws {
        let rig = try PlantRig(kind: .sunflower, parts: try parts(), growth: 4, dryness: 0)
        let stem = rig.chains[0]
        expectNear(stem.px[stem.n], 10.86884)
        expectNear(stem.py[stem.n], -219.34282)
        expectNear(rig.heads[0].radius, 49.68)
    }

    @Test func freshDaisyStandsWhereThePrototypeDoes() throws {
        let rig = try PlantRig(kind: .daisy, parts: try parts(), growth: 4, dryness: 0)
        let stem = rig.chains[0]
        expectNear(stem.px[stem.n], 1.95265)
        expectNear(stem.py[stem.n], -197.8239)
        expectNear(stem.ang[stem.n - 1], 0.0831, 1e-3)
        expectNear(rig.heads[0].x, 3.92067)
        expectNear(rig.heads[0].y, -211.48285)
        var clock = 0.0
        for _ in 0..<30 {
            clock += 1.0 / 60
            rig.step(dt: 1.0 / 60, time: clock, wind: 0)
            rig.pose()
        }
        #expect(rig.isCalm, "a settled plant left alone in still air rests")
        expectNear(stem.px[stem.n], 1.95265, 0.05)
    }

    @Test func driedDaisyHangsAndDropsItsPetals() throws {
        let rig = try PlantRig(kind: .daisy, parts: try parts(), growth: 4, dryness: 3)
        let stem = rig.chains[0]
        expectNear(stem.px[stem.n], 79.57458)
        expectNear(stem.py[stem.n], -100.47758)
        let rigid = rig.items.filter { if case .rigid = $0 { true } else { false } }.count
        #expect(rigid == 21)
    }

    @Test func ripeTomatoHangsWhereThePrototypeDoes() throws {
        let rig = try PlantRig(kind: .tomato, parts: try parts(), growth: 4, dryness: 0)
        let fruit = rig.fruits[0]
        expectNear(fruit.x, 41.32845)
        expectNear(fruit.y, -82.6749)
        expectNear(fruit.r, 23.61312)
        #expect(rig.fruits.count == 7)
        #expect(rig.items.count == 59)
    }

    @Test func fingerSweepPushesTheDaisyAside() throws {
        let rig = try PlantRig(kind: .daisy, parts: try parts(), growth: 4, dryness: 0)
        let dt = 1.0 / 60, frames = 40
        var clock = 0.0, previous = Vec2.zero, touchFrames = 0
        for f in 0..<frames {
            clock += dt
            let u = Double(f) / Double(frames - 1)
            let p = Vec2(x: -60 + 120 * u, y: -30 - 140 * u)
            let v = f == 0 ? Vec2.zero : (p - previous) / dt
            previous = p
            if rig.step(dt: dt, time: clock, wind: 0, finger: RigFinger(position: p, velocity: v, radius: 15)) {
                touchFrames += 1
            }
            rig.pose()
        }
        let stem = rig.chains[0]
        expectNear(stem.px[stem.n], 77.51703)
        expectNear(stem.py[stem.n], -176.95289)
        #expect(touchFrames == 8)
        #expect(!rig.isCalm)
    }

    @Test func wateringFeedsThePotAndBeadsALeaf() throws {
        let result = try water(soil: Vec2(x: 0, y: 0), shelfY: 60)
        expectNear(result.water, 1.1236, 1e-3)
        expectNear(result.wet, 0.914, 1e-3)
        #expect(result.beads == 2)
        #expect(result.patters == 60)
    }

    @Test func wateringLandsTheSameWhereverThePotStands() throws {
        let result = try water(soil: Vec2(x: 200, y: 300), shelfY: 360)
        expectNear(result.water, 1.1236, 1e-3)
        #expect(result.beads == 2)
        #expect(result.patters == 60)
    }

    @Test func placementMapsSceneToRigSpace() {
        let at = RigPlacement(soil: Vec2(x: 100, y: 400), scale: 0.5, potWidth: 120, shelfY: 430)
        #expect(at.rigPoint(Vec2(x: 110, y: 380)) == Vec2(x: 20, y: -40))
        #expect(at.scenePoint(Vec2(x: 20, y: -40)) == Vec2(x: 110, y: 380))
    }

    @Test func paintAgesLikeThePrototypeWash() {
        #expect(PlantColor.paint("#8ea83a", dryness: 0) == PlantColor.RGB(r: 142, g: 168, b: 58))
        #expect(PlantColor.paint("#8ea83a", dryness: 2) == PlantColor.RGB(r: 175, g: 172, b: 67))
        #expect(PlantColor.paint("#fc4a27", dryness: 0, ripeness: 0) == PlantColor.RGB(r: 168, g: 186, b: 52))
        #expect(PlantColor.paint("#fc4a27", dryness: 2.5, ripeness: 0.7) == PlantColor.RGB(r: 192, g: 139, b: 57))
    }

    @Test func deadLeavesGoGrey() {
        #expect(PlantColor.paint("#8ea83a", dryness: 4) == PlantColor.RGB(r: 129, g: 111, b: 76))
    }

    @Test func aSeedWaitsUnderTheSoilWithNothingAboveIt() throws {
        let rig = try PlantRig(kind: .daisy, parts: try parts(), growth: 0, dryness: 0)
        #expect(rig.items.isEmpty)
        #expect(rig.startMark != nil)
    }

    @Test func aCutLeafFallsAndGrowsBackWithWater() throws {
        let rig = try PlantRig(kind: .daisy, parts: try parts(), growth: 4, dryness: 0)
        let leaf = try #require(rig.items.compactMap { if case .leaf(let leaf) = $0 { leaf } else { nil } }.first)
        let across = Vec2(x: leaf.spine[18], y: leaf.spine[19])
        let from = Vec2(x: across.x - 20, y: across.y - 20), to = Vec2(x: across.x + 20, y: across.y + 20)
        #expect(rig.cut(from: from, to: to))
        #expect(!rig.cut(from: from, to: to), "a second cut inside 0.11 s is the same swipe")
        let chain = rig.chains[leaf.chain]
        expectNear(chain.cutAt, 45.1584)
        #expect(rig.loose.count == 1)
        #expect(rig.hasCuts)

        var clock = 0.0
        for _ in 0..<90 {
            clock += 1.0 / 60
            rig.step(dt: 1.0 / 60, time: clock, wind: 0)
            rig.pose()
        }
        let piece = try #require(rig.loose.first)
        expectNear(piece.position.x, -58.29321)
        expectNear(piece.position.y, 41.09354)
        #expect(chain.isCut, "nothing grows back until it is watered")

        rig.regrow()
        for _ in 0..<67 {
            clock += 1.0 / 60
            rig.step(dt: 1.0 / 60, time: clock, wind: 0)
            rig.pose()
        }
        #expect(!chain.isCut)
        #expect(rig.isCalm)
    }

    @Test func partsFileOpensItsIndexAndRejectsAnythingElse() throws {
        let parts = try parts()
        #expect(parts.names.count == 588)
        #expect(try parts.part(named: "leafA").length == 307.2)
        #expect(!parts.layers(of: try parts.part(named: "leafA")).isEmpty)
        #expect(throws: PlantPartsError.missingPart("nope")) { try parts.part(named: "nope") }
        #expect(throws: PlantPartsError.self) { try PlantParts(data: Data("{}".utf8)) }
    }

    @Test func partsFileOpensFast() throws {
        let url = try #require(Bundle.main.url(forResource: "GardenParts", withExtension: "bin"))
        let clock = ContinuousClock()
        var parts: PlantParts?
        let open = try clock.measure { parts = try PlantParts(contentsOf: url) }
        let loaded = try #require(parts)
        let build = try clock.measure {
            _ = try PlantRig(kind: .daisy, parts: loaded, growth: 4, dryness: 0)
            _ = try PlantRig(kind: .tomato, parts: loaded, growth: 4, dryness: 0)
        }
        print("GardenParts.bin open: \(open), first daisy and tomato: \(build)")
        #expect(open < .seconds(1))
    }

    /// The prototype's watering run: one drop a frame for a second, across the pot, from 260 pt above the soil.
    private func water(soil: Vec2, shelfY: Double) throws -> (water: Double, wet: Double, beads: Int, patters: Int) {
        let rig = try PlantRig(kind: .daisy, parts: try parts(), growth: 4, dryness: 0)
        let at = RigPlacement(soil: soil, scale: 1, potWidth: 130, shelfY: shelfY)
        let water = GardenWater(seed: 12345)
        let dt = 1.0 / 60
        var clock = 0.0, patters = 0
        for f in 0..<150 {
            clock += dt
            if f < 60 {
                water.emit(at: Vec2(x: soil.x - 70 + 140 * Double(f) / 59, y: soil.y - 260), velocity: Vec2(x: 6, y: 90),
                           radius: 2.4, shelf: 0)
            }
            rig.step(dt: dt, time: clock, wind: 0, floor: at.floor)
            patters += water.step(dt: dt, plants: [GardenWater.Plant(rig: rig, at: at, shelf: 0)], shelves: [shelfY + 3]).landings.count
            rig.pose()
        }
        return (rig.water, rig.wet, rig.chains.reduce(0) { $0 + $1.beads.count }, patters)
    }
}
