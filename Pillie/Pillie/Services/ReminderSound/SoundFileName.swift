//
//  SoundFileName.swift
//  Pillie
//

import Foundation

/// Turns file names into sound names, and sound names into file names.
nonisolated enum SoundFileName {
    /// The name a file was given, when a person gave it: "Owl voice memo" from
    /// `../Owl  voice..memo.caf`. Nil for a name that is mostly digits or
    /// codes, like `PTT-20240101-WA0003.opus` or `IMG_1234.m4a`, and for an
    /// empty one, so the default name shows instead.
    static func displayName(fromFileName raw: String) -> String? {
        let last = raw.split(whereSeparator: { "/\\:".contains($0) }).last.map(String.init) ?? ""
        let words = String(String.UnicodeScalarView(withoutExtension(last).unicodeScalars.compactMap(readable)))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        let name = String(words.prefix(CustomSound.nameLimit))
            .trimmingCharacters(in: .whitespaces)

        let letters = name.filter(\.isLetter).count
        let visible = name.filter { !$0.isWhitespace }.count
        guard letters > 0, letters * 2 >= visible, UUID(uuidString: name) == nil else { return nil }
        return name
    }

    /// A file name for a sound someone shares: "Take your pill bestie" stays
    /// as it is, and anything outside letters, digits, spaces, `-` and `'`
    /// goes, so the name is safe on any phone.
    static func shareBaseName(for name: String, fallback: String) -> String {
        let kept = name.map { character -> Character in
            character.isLetter || character.isNumber || "-'".contains(character) ? character : " "
        }
        let words = String(kept)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        let base = String(words.prefix(CustomSound.nameLimit)).trimmingCharacters(in: .whitespaces)
        return base.isEmpty ? fallback : base
    }

    /// Drops an extension of one to five letters or digits, like `.caf` or `.opus`.
    private static func withoutExtension(_ name: String) -> String {
        guard let dot = name.lastIndex(of: ".") else { return name }
        let ext = name[name.index(after: dot)...]
        guard (1...5).contains(ext.count),
              ext.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) })
        else { return name }
        return String(name[..<dot])
    }

    /// `_`, `.` and control characters such as a tab read as spaces.
    /// Invisible format characters, such as a right-to-left override, go;
    /// the joiner inside emoji stays.
    private static func readable(_ scalar: Unicode.Scalar) -> Unicode.Scalar? {
        if scalar == "_" || scalar == "." { return " " }
        switch scalar.properties.generalCategory {
        case .control, .lineSeparator, .paragraphSeparator: return " "
        case .format: return scalar == "\u{200D}" ? scalar : nil
        default: return scalar
        }
    }
}
