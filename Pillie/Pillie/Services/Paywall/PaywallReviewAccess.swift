//
//  PaywallReviewAccess.swift
//  Pillie
//

import StoreKit
import os

/// Who `pillie://review/paywalls` opens for. App Review and TestFlight run in Apple's sandbox;
/// a copy bought on the App Store does not, and there the link does nothing.
enum PaywallReviewAccess {
    static func isOpen() async -> Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        // The receipt's name answers at once. `AppTransaction` can put up an Apple Account
        // sign-in when it has nothing on file, so it is asked only when the name says App Store.
        if Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt" { return true }
        do {
            return try await isOpen(in: AppTransaction.shared.payloadValue.environment)
        } catch {
            // Closed: the page sells real plans, and a customer whose check fails must not reach it.
            os.Logger(subsystem: "com.idrisskone.pillie", category: "links")
                .error("paywall review link: app transaction failed: \(error, privacy: .public)")
            return false
        }
        #endif
    }

    static func isOpen(in environment: AppStore.Environment) -> Bool {
        environment != .production
    }
}
