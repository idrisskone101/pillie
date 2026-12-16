import SwiftUI

/// One plant in the seed menu (`.tile`): its picture fully grown, its name, what it goes into the
/// soil as, and its price. A plant she cannot afford is faded and can still be picked. A long name
/// wraps at a syllable, and the menu's row grows with it.
struct SeedTile: View {
    let kind: PlantKind
    let isPicked: Bool
    let canAfford: Bool
    let onPick: () -> Void

    @Environment(\.locale) private var locale

    private static let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

    var body: some View {
        Button(action: onPick) {
            VStack(spacing: 0) {
                SeedPicture(kind: kind, box: CGSize(width: 72, height: 60))
                    .frame(maxWidth: .infinity)
                Text(GardenCopy.name(of: kind, locale: locale).softHyphenated(for: locale))
                    .font(.pillie(14, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                Text(GardenCopy.start(of: kind, locale: locale))
                    .font(.pillie(11.5, weight: .semibold))
                    .foregroundStyle(PillieTheme.textMuted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(isPicked ? PillieTheme.cardWhite : PillieTheme.bg, in: Self.shape)
            .overlay(Self.shape.strokeBorder(isPicked ? PillieTheme.textPrimary : PillieTheme.listLine, lineWidth: isPicked ? 2 : 1))
            .overlay(alignment: .topTrailing) { price.padding(6) }
            .contentShape(Self.shape)
            .opacity(canAfford ? 1 : 0.42)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: GardenCopy.tile(kind, locale: locale)))
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityIdentifier("seedTile.\(kind.rawValue)")
    }

    /// The price chip in the corner (`.tile em`).
    private var price: some View {
        HStack(spacing: 2) {
            Image("GardenSeed")
                .resizable()
                .scaledToFit()
                .frame(width: 10)
            Text(kind.row.price, format: .number.locale(locale))
                .font(.pillie(12, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
        }
        .padding(.vertical, 2)
        .padding(.leading, 5)
        .padding(.trailing, 7)
        .background(PillieTheme.cardWhite, in: Capsule())
        .overlay(Capsule().strokeBorder(PillieTheme.listLine, lineWidth: 1))
    }
}

private extension String {
    /// The word with a soft hyphen wherever the language may break it (the board's
    /// `hyphens: manual`), so a name wider than a tile breaks at a syllable.
    func softHyphenated(for locale: Locale) -> String {
        let language = locale as CFLocale
        guard CFStringIsHyphenationAvailableForLocale(language) else { return self }
        let word = NSMutableString(string: self)
        var end = word.length
        while end > 0 {
            let place = CFStringGetHyphenationLocationBeforeIndex(word, end, CFRange(location: 0, length: word.length), 0, language, nil)
            guard place != kCFNotFound, place > 0 else { break }
            word.insert("\u{00AD}", at: place)
            end = place
        }
        return word as String
    }
}
