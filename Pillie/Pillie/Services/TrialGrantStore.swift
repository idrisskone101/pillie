//
//  TrialGrantStore.swift
//  Pillie
//

import Foundation
import Security

/// Persistence seam for the Reverse Trial grant timestamp, its day ledger, and
/// the immutable terms cohort (ADRs 0007/0008). `trialActive` is always
/// re-derived through `ReverseTrialClock` so the trial state cannot be edited
/// independently; the cohort may be recorded before grant so reinstalling
/// mid-onboarding cannot move an installation across the cutover.
nonisolated protocol TrialGrantStoring {
    func loadGrantDate() -> Date?
    func saveGrantDate(_ date: Date)
    /// The time zone the grant was made in, so its date holds through travel.
    /// Cleared with the grant.
    func loadGrantZone() -> String?
    func saveGrantZone(_ identifier: String)
    func loadTermsCohort() -> TrialTermsCohort?
    func saveTermsCohort(_ cohort: TrialTermsCohort)
    func loadDayLedger() -> TrialDayLedger?
    func saveDayLedger(_ ledger: TrialDayLedger)
    func clearDayLedger()
    /// The install's trial day rule. Kept by `clearGrantDate`: it never changes once set.
    func loadDayRule() -> TrialDayRule?
    func saveDayRule(_ rule: TrialDayRule)
    /// The trial_length_v1 length chosen at grant. Missing means 14 days.
    func loadTrialLength() -> TrialLength?
    func saveTrialLength(_ length: TrialLength)
    /// Removes the grant, its day ledger, the cohort, and the trial length.
    func clearGrantDate()
    /// When the early gift was handed out (ADR 0008). Kept by
    /// `clearGrantDate`: the gift belongs to the install, not to a trial,
    /// and its 30 days must never restart.
    func loadEarlyGiftStart() -> Date?
    func saveEarlyGiftStart(_ date: Date)
    /// Simulator QA only: production never clears the gift.
    func clearEarlyGiftStart()
}

/// Keychain-backed grant store — the app's first Keychain use, deliberately:
/// every other Pillie value lives in UserDefaults, which a delete-and-reinstall
/// wipes, and a reinstall must not restart the 14-day clock (ADR 0007 accepts
/// the remaining abuse leakage for v1). `ThisDeviceOnly` keeps the grant out of
/// iCloud Keychain sync so one user's trial does not follow them across devices.
/// `nonisolated`: Keychain Services is thread-safe, and the module's MainActor
/// default isolation would otherwise give this class an isolated deinit, which
/// the Xcode 27 beta hosted-XCTest runner crashes on.
nonisolated final class KeychainTrialGrantStore: TrialGrantStoring {
    private static let service = "com.idrisskone.pillie.reverse-trial"
    private static let account = "reverse_trial_grant_date"
    private static let zoneAccount = "reverse_trial_grant_zone"
    private static let cohortAccount = "reverse_trial_terms_cohort"
    private static let ledgerAccount = "reverse_trial_day_ledger"
    private static let dayRuleAccount = "reverse_trial_day_rule"
    private static let lengthAccount = "reverse_trial_length"
    private static let earlyGiftAccount = "early_gift_start"

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: Self.account,
        ]
    }

    private var cohortQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: Self.cohortAccount,
        ]
    }

    private var dayRuleQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: Self.dayRuleAccount,
        ]
    }

    private var lengthQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: Self.lengthAccount,
        ]
    }

    private var earlyGiftQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: Self.earlyGiftAccount,
        ]
    }

    private var zoneQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: Self.zoneAccount,
        ]
    }

    private var ledgerQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: Self.ledgerAccount,
        ]
    }

    func loadGrantDate() -> Date? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let string = String(data: data, encoding: .utf8),
              let interval = TimeInterval(string)
        else { return nil }
        return Date(timeIntervalSince1970: interval)
    }

    func saveGrantDate(_ date: Date) {
        let data = Data(String(date.timeIntervalSince1970).utf8)

        var attributes = baseQuery
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status == errSecDuplicateItem {
            SecItemUpdate(baseQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
    }

    func loadGrantZone() -> String? {
        var query = zoneQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func saveGrantZone(_ identifier: String) {
        let data = Data(identifier.utf8)
        var attributes = zoneQuery
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status == errSecDuplicateItem {
            SecItemUpdate(zoneQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
    }

    func loadTermsCohort() -> TrialTermsCohort? {
        var query = cohortQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let rawValue = String(data: data, encoding: .utf8)
        else { return nil }
        return TrialTermsCohort(rawValue: rawValue)
    }

    func saveTermsCohort(_ cohort: TrialTermsCohort) {
        let data = Data(cohort.rawValue.utf8)
        var attributes = cohortQuery
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status == errSecDuplicateItem {
            SecItemUpdate(cohortQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
    }

    func loadDayLedger() -> TrialDayLedger? {
        var query = ledgerQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data
        else { return nil }
        return try? JSONDecoder().decode(TrialDayLedger.self, from: data)
    }

    func saveDayLedger(_ ledger: TrialDayLedger) {
        guard let data = try? JSONEncoder().encode(ledger) else { return }
        var attributes = ledgerQuery
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status == errSecDuplicateItem {
            SecItemUpdate(ledgerQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
    }

    func clearDayLedger() {
        SecItemDelete(ledgerQuery as CFDictionary)
    }

    func loadDayRule() -> TrialDayRule? {
        var query = dayRuleQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let rawValue = String(data: data, encoding: .utf8)
        else { return nil }
        return TrialDayRule(rawValue: rawValue)
    }

    func saveDayRule(_ rule: TrialDayRule) {
        let data = Data(rule.rawValue.utf8)
        var attributes = dayRuleQuery
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status == errSecDuplicateItem {
            SecItemUpdate(dayRuleQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
    }

    func loadTrialLength() -> TrialLength? {
        var query = lengthQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let rawValue = String(data: data, encoding: .utf8)
        else { return nil }
        return TrialLength(rawValue: rawValue)
    }

    func saveTrialLength(_ length: TrialLength) {
        let data = Data(length.rawValue.utf8)
        var attributes = lengthQuery
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status == errSecDuplicateItem {
            SecItemUpdate(lengthQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
    }

    func clearGrantDate() {
        SecItemDelete(baseQuery as CFDictionary)
        SecItemDelete(zoneQuery as CFDictionary)
        SecItemDelete(cohortQuery as CFDictionary)
        SecItemDelete(ledgerQuery as CFDictionary)
        SecItemDelete(lengthQuery as CFDictionary)
    }

    func loadEarlyGiftStart() -> Date? {
        var query = earlyGiftQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let string = String(data: data, encoding: .utf8),
              let interval = TimeInterval(string)
        else { return nil }
        return Date(timeIntervalSince1970: interval)
    }

    func saveEarlyGiftStart(_ date: Date) {
        let data = Data(String(date.timeIntervalSince1970).utf8)
        var attributes = earlyGiftQuery
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status == errSecDuplicateItem {
            SecItemUpdate(earlyGiftQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
    }

    func clearEarlyGiftStart() {
        SecItemDelete(earlyGiftQuery as CFDictionary)
    }
}

/// Process-lifetime grant store. Hosted tests start from it so a trial left in the
/// simulator Keychain by manual QA cannot turn a "free user" test into a trial user.
/// `TrialGrantStoreTests` runs the same contract against the Keychain store.
nonisolated final class InMemoryTrialGrantStore: TrialGrantStoring {
    private(set) var grantDate: Date?
    private(set) var grantZone: String?
    private(set) var termsCohort: TrialTermsCohort?
    private(set) var dayLedger: TrialDayLedger?
    private(set) var dayRule: TrialDayRule?
    private(set) var trialLength: TrialLength?
    private(set) var earlyGiftStart: Date?

    func loadGrantDate() -> Date? { grantDate }
    func saveGrantDate(_ date: Date) { grantDate = date }
    func loadGrantZone() -> String? { grantZone }
    func saveGrantZone(_ identifier: String) { grantZone = identifier }
    func loadTermsCohort() -> TrialTermsCohort? { termsCohort }
    func saveTermsCohort(_ cohort: TrialTermsCohort) { termsCohort = cohort }
    func loadDayLedger() -> TrialDayLedger? { dayLedger }
    func saveDayLedger(_ ledger: TrialDayLedger) { dayLedger = ledger }
    func clearDayLedger() { dayLedger = nil }
    func loadDayRule() -> TrialDayRule? { dayRule }
    func saveDayRule(_ rule: TrialDayRule) { dayRule = rule }
    func loadTrialLength() -> TrialLength? { trialLength }
    func saveTrialLength(_ length: TrialLength) { trialLength = length }
    func clearGrantDate() {
        grantDate = nil
        grantZone = nil
        termsCohort = nil
        dayLedger = nil
        trialLength = nil
    }
    func loadEarlyGiftStart() -> Date? { earlyGiftStart }
    func saveEarlyGiftStart(_ date: Date) { earlyGiftStart = date }
    func clearEarlyGiftStart() { earlyGiftStart = nil }
}
