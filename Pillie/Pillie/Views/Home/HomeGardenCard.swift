import SwiftUI

/// The garden under the pill pack on Home (`.gcard`): the seeds, the can's row and two shelves.
/// The whole card opens the Garden tab. A hidden or locked garden has no card, and the check is
/// made here so that Home does not follow every change to the garden.
struct HomeGardenCard: View {
    let gardenStore: GardenStore

    @Environment(PillStore.self) private var store
    @Environment(\.locale) private var locale
    @Environment(\.displayScale) private var displayScale

    @State private var picture: HomeGardenPicture?
    @State private var shelvesWidth: CGFloat = 0

    private var garden: Garden { gardenStore.garden }

    private var subject: HomeGardenPicture.Subject {
        HomeGardenPicture.Subject(garden: garden, width: shelvesWidth, displayScale: displayScale)
    }

    var body: some View {
        if gardenStore.access == .open {
            card.padding(.top, 16)
        }
    }

    private var card: some View {
        let row = HomeGardenRow(garden, rest: gardenStore.rest(from: store), pillTakenAt: store.takenAt(on: store.today))
        return Button {
            gardenStore.saw(.homeCardTapped(row.button == .water ? .pour : .open))
            NotificationCenter.default.post(name: .pillieOpenTab, object: PillieTab.garden, userInfo: [GardenEvent.OpenSource.userInfoKey: GardenEvent.OpenSource.homeCard])
        } label: {
            VStack(spacing: 0) {
                header
                HomeGardenRowView(row: row)
                    .padding(.top, 12)
                shelves
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(PillieTheme.cardWhite)
                    .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(PillieTheme.listLine, lineWidth: 1))
            }
            .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(GardenCopy.homeCard(row, seeds: garden.seeds, locale: locale))
        .accessibilityIdentifier("homeGardenCard")
        // The Garden tab changes the garden pot by pot. The picture catches up when she leaves it.
        .task(id: gardenStore.isShowing ? nil : subject) {
            guard !gardenStore.isShowing, picture?.subject != subject else { return }
            picture = HomeGardenPicture(subject)
        }
    }

    /// `.gh`: the title and the seeds she holds.
    private var header: some View {
        HStack(spacing: 8) {
            Text(GardenCopy.text("garden.navigation.title", locale: locale))
                .font(.pillie(20, weight: .bold))
                .pillieTracking(20 * -0.01)
                .foregroundStyle(PillieTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Spacer(minLength: 0)
            HStack(spacing: 5) {
                Image("GardenSeed")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 18, height: 18)
                    .accessibilityHidden(true)
                Text(garden.seeds, format: .number.locale(locale))
                    .font(.pillie(16, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
            }
            .padding(.vertical, 5)
            .padding(.leading, 8)
            .padding(.trailing, 12)
            .background(Capsule().fill(PillieTheme.bg))
            .overlay(Capsule().strokeBorder(PillieTheme.listLine, lineWidth: 1))
        }
        .padding(.leading, 8)
        .padding(.trailing, 6)
    }

    /// The picture is a drawing of the wall, so it reads left to right in every language.
    private var shelves: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: subject.height)
            .overlay { picture?.image.resizable() }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { shelvesWidth = $0 }
            .accessibilityHidden(true)
    }
}

/// `.gcan`: the can, what it says, and Water or Open. At accessibility sizes Water or Open goes
/// under the words.
private struct HomeGardenRowView: View {
    let row: HomeGardenRow

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 12) {
            picture
                .frame(width: 48, height: 44)
                .accessibilityHidden(true)
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    words
                    if let button = row.button {
                        label(button)
                    }
                }
            } else {
                words
                if let button = row.button {
                    label(button)
                }
            }
        }
        .padding(10)
        .frame(minHeight: 64)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(row.hint.isWarning ? Color(hex: "FFF6EC") : PillieTheme.bg)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(row.hint.isWarning ? Color(hex: "F6E3CC") : PillieTheme.listLine, lineWidth: 1)
                )
        }
    }

    private var words: some View {
        let line = GardenCopy.line(row.hint, locale: locale)
        return VStack(alignment: .leading, spacing: 1) {
            Text(line.status)
                .font(.pillie(15, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
            Text(line.hint)
                .font(.pillie(13, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var picture: some View {
        switch row.picture {
        case .can(let hasWater):
            Image("GardenCan")
                .resizable()
                .scaledToFit()
                .frame(width: 50)
                .saturation(hasWater ? 1 : 0.25)
                .opacity(hasWater ? 1 : 0.5)
        case .moon:
            PillieIcon(.moon, tone: .lavender, size: 30)
        case .drops:
            HomeGardenDrops()
        }
    }

    /// `.gb`, and `.gb.q` for Open. The card is the button; this is where it says so.
    private func label(_ button: HomeGardenRow.Button) -> some View {
        let isQuiet = button == .open
        return Text(GardenCopy.text(button.key, locale: locale))
            .font(.pillie(15, weight: .bold))
            .foregroundStyle(isQuiet ? PillieTheme.textPrimary : .white)
            .lineLimit(1)
            .padding(.horizontal, 18)
            .frame(minHeight: 40)
            .background(Capsule().fill(isQuiet ? PillieTheme.cardWhite : PillieTheme.textPrimary))
            .overlay { if isQuiet { Capsule().strokeBorder(PillieTheme.listLine, lineWidth: 1.5) } }
            .fixedSize()
    }
}

/// Three drops (`.drs`), for a garden the pill waters.
private struct HomeGardenDrops: View {
    private static let spots = [CGPoint(x: 4, y: 3), CGPoint(x: 20, y: 11), CGPoint(x: 8, y: 21)]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Self.spots.indices, id: \.self) { index in
                Drop()
                    .fill(Color(hex: "7FC0EE"))
                    .overlay(Drop().stroke(PillieTheme.textPrimary, lineWidth: 1.6))
                    .frame(width: 8, height: 12)
                    .offset(x: Self.spots[index].x, y: Self.spots[index].y)
            }
        }
        .frame(width: 36, height: 36, alignment: .topLeading)
        .environment(\.layoutDirection, .leftToRight)
    }

    private struct Drop: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                path.addCurve(
                    to: CGPoint(x: rect.midX, y: rect.maxY),
                    control1: CGPoint(x: rect.maxX + rect.width * 0.25, y: rect.midY),
                    control2: CGPoint(x: rect.maxX, y: rect.maxY)
                )
                path.addCurve(
                    to: CGPoint(x: rect.midX, y: rect.minY),
                    control1: CGPoint(x: rect.minX, y: rect.maxY),
                    control2: CGPoint(x: rect.minX - rect.width * 0.25, y: rect.midY)
                )
            }
        }
    }
}
