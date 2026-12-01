//
//  ScriptFallbackTests.swift
//  PillieTests
//

import CoreText
import Foundation
import Testing
import UIKit

@testable import Pillie

struct ScriptFallbackTests {
    private static let nonLatin = [
        "ar", "bn", "el", "gu", "hi", "ja", "kn", "ko", "ml", "mr",
        "or", "pa", "ru", "ta", "te", "th", "uk", "ur", "zh-Hans", "zh-Hant"
    ]

    @Test func `Every shipped non-Latin language has a fallback and every Latin one keeps plain Allo`() {
        let shipped = AppLanguage.allCases.filter { $0 != .system }.map(\.catalogIdentifier)
        let withFallback = shipped.filter { ScriptFallback.of(Locale(identifier: $0)) != nil }

        #expect(withFallback.sorted() == Self.nonLatin)
        #expect(ScriptFallback.of(Locale(identifier: "vi")) == nil)
        #expect(ScriptFallback.of(Locale(identifier: "pt-BR")) == nil)
    }

    @Test func `Region and script subtags resolve to the language`() {
        #expect(ScriptFallback.of(Locale(identifier: "ar_SA")) == ScriptFallback.of(Locale(identifier: "ar")))
        #expect(ScriptFallback.of(Locale(identifier: "zh-Hant-TW")) != nil)
    }

    @Test func `Weights pass through, except Medium goes to Regular for Thai and Urdu`() throws {
        let russian = try #require(ScriptFallback.of(Locale(identifier: "ru")))
        let weights: [PillieFontWeight] = [.regular, .medium, .semibold, .bold, .extraBold]
        #expect(weights.map(russian.fallbackWeight(for:)) == weights)

        for code in ["th", "ur"] {
            let script = try #require(ScriptFallback.of(Locale(identifier: code)))
            #expect(script.fallbackWeight(for: .medium) == .regular)
            #expect(script.fallbackWeight(for: .bold) == .bold)
        }
    }

    @Test func `Allo stops 400 to 800 sit on Regular to Heavy`() {
        let weights: [PillieFontWeight] = [.regular, .medium, .semibold, .bold, .extraBold]
        #expect(weights.map(\.systemWeight) == [.regular, .medium, .semibold, .bold, .heavy])
    }

    @Test func `Arabic, Urdu, Indic and Thai drop letter spacing, the rest keep it`() {
        let unspaced = Self.nonLatin.filter { ScriptFallback.of(Locale(identifier: $0))?.keepsLetterSpacing == false }
        #expect(unspaced == ["ar", "bn", "gu", "hi", "kn", "ml", "mr", "or", "pa", "ta", "te", "th", "ur"])
    }

    @Test(arguments: [
        ("ru", "Сегодня", ".SFUIRounded"),
        ("el", "Σήμερα", ".SFUIRounded"),
        ("ar", "اليوم", ".SFArabicRounded"),
        ("hi", "आज", ".SFDevanagari"),
        ("ja", "今日", ".HiraKakuInterface")
    ])
    func `Allo hands the title to the rounded system font for its script`(
        language: String, title: String, expectedPrefix: String
    ) throws {
        let font = try #require(ScriptFontCascade.font(
            name: "AlloVariable-ExtraBold", systemWeight: .heavy, size: 42, language: language
        ))
        let drawn = CTFontCreateForString(font as CTFont, title as CFString, CFRange(location: 0, length: title.utf16.count))
        let name = CTFontCopyPostScriptName(drawn) as String
        #expect(name.hasPrefix(expectedPrefix), "\(language) draws with \(name)")
    }

    @Test(arguments: ["ar", "ja"])
    func `Digits stay in Allo`(language: String) throws {
        let font = try #require(ScriptFontCascade.font(
            name: "AlloVariable-Bold", systemWeight: .bold, size: 17, language: language
        ))
        let drawn = CTFontCreateForString(font as CTFont, "8:00 17" as CFString, CFRange(location: 0, length: 7))
        #expect((CTFontCopyPostScriptName(drawn) as String).hasPrefix("AlloVariable"))
    }

    @Test func `Russian draws five distinct weights from 400 to 800`() throws {
        let weights: [PillieFontWeight] = [.regular, .medium, .semibold, .bold, .extraBold]
        let names = try weights.map { weight in
            let font = try #require(ScriptFontCascade.font(
                name: weight.fontName, systemWeight: weight.systemWeight, size: 20, language: "ru"
            ))
            let drawn = CTFontCreateForString(font as CTFont, "Сегодня" as CFString, CFRange(location: 0, length: 7))
            return CTFontCopyPostScriptName(drawn) as String
        }
        #expect(Set(names).count == 5, "\(names)")
    }
}
