//
//  AcquisitionSource.swift
//  Pillie
//

import Foundation

enum AcquisitionSource: String, CaseIterable, Hashable, Identifiable {
    case tiktok
    case instagram
    case appStoreSearch
    case friendOrWordOfMouth
    case reddit
    case other

    static let allCases: [AcquisitionSource] = [
        .tiktok,
        .instagram,
        .appStoreSearch,
        .reddit,
        .other
    ]

    var id: String { rawValue }

    var title: String {
        localizedTitle()
    }

    func localizedTitle(locale: Locale = PillieLocalization.appLocale) -> String {
        let key = switch self {
        case .tiktok: "onboarding.acquisition.tiktok"
        case .instagram: "onboarding.acquisition.instagram"
        case .appStoreSearch: "onboarding.acquisition.app_store"
        case .friendOrWordOfMouth: "onboarding.acquisition.friend"
        case .reddit: "onboarding.acquisition.reddit"
        case .other: "onboarding.acquisition.other"
        }
        return PillieLocalization.string(key, locale: locale)
    }
}
