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

    private static let storageKey = "garden.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        garden = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(Garden.self, from: $0) } ?? Garden()
    }

    /// Catches the garden up with the days the streak has counted since it last looked.
    func settle(from store: PillStore) {
        guard followsStreak else { return }
        let today = DayStamp(store.today)
        change { $0.settle(store.gardenDays(after: $0.settledThrough), today: today) }
    }

    @discardableResult
    func plant(_ species: PlantSpecies, in pot: Int) -> Bool {
        change { $0.plant(species, in: pot) }
    }

    @discardableResult
    func water(_ pot: Int) -> Bool {
        change { $0.water(pot) }
    }

    @discardableResult
    func buyNextShelf() -> Bool {
        change { $0.buyNextShelf() }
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
