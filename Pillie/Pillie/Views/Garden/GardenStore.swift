import Foundation
import Observation
import os

/// The saved garden. Views read `garden` and change it through here, so every change is kept.
@MainActor
@Observable
final class GardenStore {
    private(set) var garden: Garden
    /// The Garden pane is on screen. Panes stay alive off screen, so the scene's clock needs telling.
    /// Leaving the pane means the new shelf has been seen.
    var isShowing = false {
        didSet { if oldValue, !isShowing { shelfSeen() } }
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var followsStreak = true

    private static let storageKey = "garden.v2"
    #if DEBUG
    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "garden")
    #endif

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        garden = Self.savedGarden(defaults: defaults) ?? Garden()
    }

    /// Missed days a bought watering can covered, read the same way `init` reads the whole
    /// garden, so `PillStore.init` agrees with it at launch.
    static func savedCoveredDays(defaults: UserDefaults = .standard) -> Set<DayStamp> {
        savedGarden(defaults: defaults)?.coveredDays ?? []
    }

    private static func savedGarden(defaults: UserDefaults) -> Garden? {
        defaults.data(forKey: storageKey).flatMap { try? JSONDecoder().decode(Garden.self, from: $0) }
    }

    /// Works the garden out again from every day it has seen, so a day fixed in History reaches it.
    @discardableResult
    func settle(from store: PillStore, hasPlus: Bool) -> [GardenChange] {
        guard followsStreak else { return [] }
        #if DEBUG
        let start = ContinuousClock.now
        #endif
        let (days, today) = gardenDays(from: store)
        let changes = change { $0.follow(days, today: today, hasPlus: hasPlus) }
        #if DEBUG
        let milliseconds = (ContinuousClock.now - start) / .milliseconds(1)
        Self.logger.notice("garden settle: \(days.count) days, \(milliseconds, format: .fixed(precision: 1)) ms, \(changes.count) changes")
        #endif
        return changes
    }

    @discardableResult
    func plant(_ kind: PlantKind, in pot: Int) -> Bool {
        !change { $0.plant(kind, in: pot) }.isEmpty
    }

    /// Pours on the pots that can take it, and answers each plant that drank, as it now stands.
    func water(_ pots: [Int]) -> [Int: GardenPlant] {
        let drinking = pots.filter(garden.canWater)
        guard !drinking.isEmpty else { return [:] }
        change { garden in
            for pot in drinking { garden.pour(pot) }
        }
        return drinking.reduce(into: [:]) { plants, pot in plants[pot] = garden.plants[pot] }
    }

    @discardableResult
    func buyCan() -> Bool {
        !change { $0.buyCan() }.isEmpty
    }

    @discardableResult
    func buyNextShelf() -> Bool {
        !change { $0.buyNextShelf() }.isEmpty
    }

    private func shelfSeen() {
        change { $0.shelfSeen() }
    }

    @discardableResult
    func remove(_ pot: Int) -> Bool {
        !change { $0.remove(pot) }.isEmpty
    }

    func setWatersItself(_ on: Bool) {
        change { $0.setWatersItself(on) }
    }

    func setHidden(_ on: Bool, from store: PillStore) {
        let (days, today) = gardenDays(from: store)
        change { $0.setHidden(on, days: days, today: today) }
    }

    /// The log from the garden's first day. A debug sample settles against none of it.
    private func gardenDays(from store: PillStore) -> (days: [GardenDay], today: DayStamp) {
        guard followsStreak else { return ([], garden.today ?? DayStamp(store.today)) }
        return (store.gardenDays(after: garden.firstDay.map { $0.advanced(by: -1) }), DayStamp(store.today))
    }

    #if DEBUG
    /// A sample stops following the streak until relaunch. Starting over follows it again.
    func take(_ request: DebugRequest) {
        switch request {
        case .show(let sample):
            followsStreak = false
            garden = sample
        case .startOver:
            followsStreak = true
            garden = Garden()
        }
        save()
    }
    #endif

    @discardableResult
    private func change<Result>(_ body: (inout Garden) -> Result) -> Result {
        var next = garden
        let result = body(&next)
        if next != garden {
            garden = next
            save()
        }
        return result
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(garden) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}

extension GardenPlant {
    /// The rig's growth, 0 planted to 4 grown.
    var growth: Double { Double(stage.rawValue) }
    /// The rig's dryness, 0 fresh to 3 dried. A dead plant is drawn dried.
    var dryness: Double { Double(min(condition.rawValue, GardenPlant.Condition.dried.rawValue)) }
}
