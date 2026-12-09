import SwiftUI

/// The seed menu (`.psheet`): every plant a batch has drawn, in three tabs with their prices. The
/// footer says what the picked plant needs, and its button hands the packet to the tray. It opens
/// whatever the garden's state, and says why when it cannot plant. At accessibility text sizes it
/// opens full height, with two plants across.
struct SeedMenuView: View {
    let garden: Garden
    let onPlant: (PlantKind) -> Void

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var picked: PlantKind?
    @State private var height: CGFloat = 640
    @State private var gridContentHeight: CGFloat = 0
    @State private var gridFrameHeight: CGFloat = 0

    private static let catalog = SeedCatalog(plants: PlantRecipe.drawn)
    /// `.pwin`'s most.
    private static let gridHeight: CGFloat = 338

    private var current: PlantKind? { picked ?? Self.catalog.opening(for: garden) }
    private var group: PlantGroup? { current?.row.group }
    private var isLarge: Bool { dynamicTypeSize.isAccessibilitySize }
    private var across: Int { isLarge ? 2 : 3 }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color(hex: "D6D3D1"))
                .frame(width: 40, height: 5)
                .padding(.bottom, 12)
                .accessibilityHidden(true)
            header
            tabs
                .padding(.vertical, 12)
            grid
            if let current {
                SeedMenuFooter(offer: SeedOffer(garden, picked: current), seeds: garden.seeds, onPlant: onPlant)
                    .padding(.top, 14)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 28)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(PillieTheme.cardWhite.ignoresSafeArea())
        // Three across holds no more than this. The accessibility sizes get their own layout.
        .dynamicTypeSize(isLarge ? DynamicTypeSize.xSmall...DynamicTypeSize.accessibility5 : DynamicTypeSize.xSmall...DynamicTypeSize.xLarge)
        .presentationDetents([isLarge ? .large : .height(height)])
        .presentationDragIndicator(.hidden)
        .presentationBackground(PillieTheme.cardWhite)
        .presentationCornerRadius(36)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("seedMenu")
    }

    /// "Seeds" with the seeds she holds (`.ph2`).
    private var header: some View {
        HStack(spacing: 8) {
            Text(GardenCopy.text("garden.seeds.title", locale: locale))
                .font(.pillie(28, weight: .extraBold))
                .pillieTracking(28 * -0.02)
                .foregroundStyle(PillieTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Image("GardenSeed")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                Text(garden.seeds, format: .number.locale(locale))
                    .font(.pillie(20, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
            }
            .padding(.vertical, 8)
            .padding(.leading, 12)
            .padding(.trailing, 16)
            .background {
                Capsule()
                    .fill(PillieTheme.cardWhite)
                    .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
            }
            .overlay(Capsule().strokeBorder(PillieTheme.listLine, lineWidth: 1))
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: GardenCopy.seedChip(garden.seeds, locale: locale)))
            .accessibilityIdentifier("seedMenuCount")
        }
        .padding(.horizontal, 4)
    }

    /// Flowers, Food and Herbs with how many plants each holds (`.ptabs`). They scroll sideways
    /// when large text makes them wider than the sheet.
    @ViewBuilder
    private var tabs: some View {
        if isLarge {
            ScrollView(.horizontal, showsIndicators: false) { tabRow }
        } else {
            tabRow
        }
    }

    private var tabRow: some View {
        HStack(spacing: 6) {
            ForEach(Self.catalog.groups, id: \.self) { tab in
                let isOn = tab == group
                let name = GardenCopy.group(tab, locale: locale)
                let count = Self.catalog.plants(in: tab).count.formatted(.number.locale(locale))
                Button {
                    picked = Self.catalog.first(in: tab, for: garden)
                } label: {
                    HStack(spacing: 4) {
                        Text(name)
                            .font(.pillie(14, weight: .bold))
                        Text(count)
                            .font(.pillie(11.5, weight: .semibold))
                            .opacity(0.7)
                    }
                    .foregroundStyle(isOn ? Color.white : PillieTheme.textMuted)
                    .lineLimit(1)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6)
                    .background(isOn ? PillieTheme.textPrimary : PillieTheme.cardWhite, in: Capsule())
                    .overlay(Capsule().strokeBorder(isOn ? PillieTheme.textPrimary : PillieTheme.listLine, lineWidth: 1))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .accessibilityLabel(Text(verbatim: "\(name), \(count)"))
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityIdentifier("seedTab.\(tab.rawValue)")
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 2)
    }

    /// Three across, rows as tall as their tallest tile, scrolling inside `.pwin` with a fade at
    /// the foot when more is below. At accessibility sizes two across, in all the room left.
    private var grid: some View {
        let plants = group.map(Self.catalog.plants(in:)) ?? []
        let across = across
        let rows = stride(from: 0, to: plants.count, by: across).map { Array(plants[$0..<min($0 + across, plants.count)]) }
        return ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 8) {
                ForEach(rows, id: \.self) { row in
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(row, id: \.self) { kind in
                            SeedTile(kind: kind, isPicked: kind == current, canAfford: garden.canAfford(kind)) {
                                picked = kind
                            }
                        }
                        ForEach(row.count..<across, id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { gridContentHeight = $0 }
        }
        .id(group)
        .frame(height: isLarge ? nil : Self.gridHeight)
        .frame(maxHeight: isLarge ? CGFloat.infinity : nil)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { gridFrameHeight = $0 }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(alignment: .bottom) {
            if gridContentHeight > (isLarge ? gridFrameHeight : Self.gridHeight) {
                LinearGradient(colors: [PillieTheme.cardWhite.opacity(0), PillieTheme.cardWhite], startPoint: .top, endPoint: .bottom)
                    .frame(height: 30)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// The picked plant's name, one line on what it needs, then the button (`.pfoot`). The button is
/// greyed when it cannot plant, and absent when she has no seeds at all.
private struct SeedMenuFooter: View {
    let offer: SeedOffer
    let seeds: Int
    let onPlant: (PlantKind) -> Void

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// At accessibility sizes the words stand over a button as wide as the sheet.
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) {
                    words
                    button
                }
            } else {
                HStack(spacing: 12) {
                    words
                    button
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.pillie(16, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .accessibilityIdentifier("seedMenuTitle")
            Text(line)
                .font(.pillie(14, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: String {
        switch offer {
        case .plant(let kind), .short(let kind, _): GardenCopy.name(of: kind, locale: locale)
        case .noSeeds: GardenCopy.text("garden.seeds.none.title", locale: locale)
        case .wallFull: GardenCopy.text("garden.seeds.full.title", locale: locale)
        }
    }

    private var line: String {
        switch offer {
        case .plant(let kind): GardenCopy.goesIn(kind, locale: locale)
        case .short(let kind, _): GardenCopy.formatted("garden.seeds.costs", locale: locale, arguments: kind.row.price, seeds)
        case .noSeeds: GardenCopy.text("garden.seeds.none.body", locale: locale)
        case .wallFull(let canOpenShelf):
            GardenCopy.text(canOpenShelf ? "garden.seeds.full.body" : "garden.seeds.full.body_whole_wall", locale: locale)
        }
    }

    @ViewBuilder
    private var button: some View {
        switch offer {
        case .plant(let kind):
            Button {
                onPlant(kind)
            } label: {
                HStack(spacing: 6) {
                    Image("GardenSeed")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18)
                        .accessibilityHidden(true)
                    Text(GardenCopy.formatted("garden.seeds.plant_for", locale: locale, arguments: kind.row.price))
                }
                .modifier(SeedMenuButtonFace(isOn: true))
            }
            .buttonStyle(.plain)
            .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
            .accessibilityIdentifier("seedMenuPlant")
        case .short(_, let missing):
            greyed(GardenCopy.formatted("garden.seeds.more_needed", locale: locale, arguments: missing))
        case .wallFull:
            greyed(GardenCopy.text("garden.seeds.full.button", locale: locale))
        case .noSeeds:
            EmptyView()
        }
    }

    /// The button that says why it cannot plant (`.btn.off`).
    private func greyed(_ label: String) -> some View {
        Button {} label: {
            Text(label).modifier(SeedMenuButtonFace(isOn: false))
        }
        .buttonStyle(.plain)
        .disabled(true)
        .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
        .accessibilityIdentifier("seedMenuPlant")
    }
}

/// The footer button's capsule (`.btn`), dark when it plants and grey when it cannot. At
/// accessibility sizes it fills the sheet's width and may take two lines.
private struct SeedMenuButtonFace: ViewModifier {
    let isOn: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        return content
            .font(.pillie(16, weight: .bold))
            .foregroundStyle(isOn ? Color.white : Color(hex: "A8A29E"))
            .lineLimit(isLarge ? 2 : 1)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, isLarge ? 8 : 0)
            .frame(maxWidth: isLarge ? CGFloat.infinity : nil, minHeight: 44)
            .frame(height: isLarge ? nil : 44)
            .background(isOn ? PillieTheme.textPrimary : Color(hex: "E7E5E4"), in: Capsule())
    }
}
