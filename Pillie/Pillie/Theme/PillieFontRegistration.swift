//
//  PillieFontRegistration.swift
//  Pillie
//

import CoreText
import Foundation

enum PillieFontRegistration {
    private static var hasRegistered = false

    private static let fontFiles = [
        "AlloVariable",
        "ReenieBeanie-Regular"
    ]

    static func registerFontsIfNeeded() {
        guard !hasRegistered else { return }
        hasRegistered = true

        for file in fontFiles {
            guard let url = Bundle.main.url(forResource: file, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
