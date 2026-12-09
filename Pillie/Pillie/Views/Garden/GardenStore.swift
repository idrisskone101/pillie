import Foundation
import Observation

/// The saved garden. Views read `garden` and change it through here, so every change is kept.
@MainActor
@Observable
final class GardenStore {
    private(set) var garden: Garden
    /// The Garden pane is on screen. Panes stay alive off screen, so the scene's clock needs telling.
    var isShowing = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var followsStreak = true

    private static let storageKey = "garden.v2"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        garden = Self.savedGarden(defaults: defaults) ?? Garden()
    }

    /// Missed days a bought watering can covered, read the same way `init` reads the whole
    /// garden, so `PillStore.init` agrees with it at launch.
    nonisolated static func savedCoveredDays(defaults: UserDefaults = .standard) -> Set<DayStamp> {
        savedGarden(defaults: defaults)?.coveredDays ?? []
    }

    private nonisolated static func savedGarden(defaults: UserDefaults) -> Garden? {
        defaults.data(forKey: storageKey).flatMap { try? JSONDecoder().decode(Garden.self, from: $0) }
    }

    /// Works the garden out again from every day it has seen, so a day fixed in History reaches it.
    func settle(from store: PillStore) {
        guard followsStreak else { return }
        let today = DayStamp(store.today)
        let days = store.gardenDays(after: garden.firstDay.map { $0.advanced(by: -1) })
        change { $0.settle(days, today: today) }
    }

    @discardableResult
    func plant(_ kind: PlantKind, in pot: Int) -> Bool {
        !change { $0.plant(kind, in: pot) }.isEmpty
    }

    @discardableResult
    func water(_ pot: Int) -> Bool {
        !change { $0.pour(pot) }.isEmpty
    }

    @discardableResult
    func buyNextShelf() -> Bool {
        !change { $0.buyNextShelf() }.isEmpty
    }

    #if DEBUG
    /// Shows a made-up garden and stops following the streak, for QA states.
    func showForDebug(_ sample: Garden) {
        followsStreak = false
        garden = sample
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

extension PlantSpecies {
    /// The plant table's row for a plant the rig can draw.
    var kind: PlantKind {
        switch self {
        case .daisy: .daisy
        case .tomato: .tomato
        }
    }
}

extension PlantKind {
    /// The rig's drawing for this plant. Nil until the rig can draw it.
    var drawn: PlantSpecies? {
        PlantSpecies.allCases.first { $0.kind == self }
    }
}

extension GardenPlant {
    /// The rig's growth, 0 planted to 4 grown.
    var growth: Double { Double(stage.rawValue) }
    /// The rig's dryness, 0 fresh to 3 dried. A dead plant is drawn dried.
    var dryness: Double { Double(min(condition.rawValue, GardenPlant.Condition.dried.rawValue)) }
}
