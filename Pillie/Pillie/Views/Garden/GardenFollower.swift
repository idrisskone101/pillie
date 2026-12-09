import SwiftUI

/// Settles the garden from the pill log whenever the log, the day, the foreground or Plus access
/// moves, so it keeps up while the Garden pane is closed. It sits beside the tabs, and only while
/// the garden switch is on, so with the switch off nothing here reads the log.
struct GardenFollower: View {
    let garden: GardenStore
    @Environment(PillStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    /// Everything settling reads. When any of it changes, the garden catches up.
    private struct Key: Equatable {
        let today: Date
        let dayRecordsRevision: Int
        let protocolChangeVersion: Int
        let isActive: Bool
        let hasPlus: Bool?
        /// A garden started over from a debug link has nothing else to wake it.
        let isNew: Bool
    }

    var body: some View {
        Color.clear
            .onChange(of: key, initial: true) { settle() }
            .onChange(of: scenePhase) { if scenePhase == .background { garden.appLeft() } }
    }

    private var key: Key {
        Key(
            today: store.today,
            dayRecordsRevision: store.dayRecordsRevision,
            protocolChangeVersion: store.protocolChangeVersion,
            isActive: scenePhase == .active,
            hasPlus: SubscriptionManager.shared.gardenPlus,
            isNew: garden.garden.today == nil
        )
    }

    private func settle() {
        guard scenePhase == .active, let hasPlus = SubscriptionManager.shared.gardenPlus else { return }
        garden.settle(from: store, hasPlus: hasPlus)
    }
}

private extension SubscriptionManager {
    /// Nil until RevenueCat answers. A subscriber reads as free until then, and a garden frozen
    /// on that would let every day since the app was last open pass as never missed.
    var gardenPlus: Bool? {
        hasPlusAccess ? true : hasResolvedEntitlement ? false : nil
    }
}
