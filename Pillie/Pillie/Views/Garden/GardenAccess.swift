import Foundation

/// What the Garden tab shows. The one place this is worked out for the app is
/// `GardenStore.access`, from `GardenSwitch.isOn`, `garden.isHidden` and `!garden.isLocked`.
enum GardenAccess: Equatable {
    case off, locked, open

    init(switchIsOn: Bool, isHidden: Bool, hasPlus: Bool) {
        self = !switchIsOn || isHidden ? .off : hasPlus ? .open : .locked
    }
}
