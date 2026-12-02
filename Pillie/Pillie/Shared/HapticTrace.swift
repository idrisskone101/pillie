//
//  HapticTrace.swift
//  Pillie
//

#if DEBUG
import os

/// Haptics cannot be felt on the simulator, so QA reads them from the app
/// log instead (category `haptics`, a flow's `log start` captures it).
enum HapticTrace {
    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "haptics")

    static func note(_ event: String) {
        logger.notice("haptic \(event, privacy: .public)")
    }
}
#endif
