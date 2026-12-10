import SwiftUI

/// What opens the missed dose page. The country is read fresh on each open, so a move or a
/// region change shows up the next time.
struct MissedDosePageRequest: Equatable, Identifiable {
    let label: MissedDosePageLabel
    /// `live` reads the storefront, then the region. A debug link pins it.
    var country: CountryChoice = .live
    var entrance: Entrance = .card
    let id = UUID()

    enum CountryChoice: Equatable {
        case live
        case pinned(String?)
    }

    /// Where the page comes from (board 3G). A card grows into it. A menu row and the
    /// Settings row have no pill on screen to grow from, so the page comes up from below.
    enum Entrance: Equatable {
        case card
        case sheet
    }

    @MainActor
    func content(now: Date = PillieClock.now, calendar: Calendar = .current) -> MissedDosePageContent {
        let locale = PillieLocalization.appLocale
        let country = switch self.country {
        case .live: MissedDoseCountry.current
        case .pinned(let pinned): pinned
        }
        let sources = MissedDoseLinkTable.shipped.sources(
            country: country,
            task: label.task,
            language: locale.language.languageCode?.identifier
        )
        return MissedDosePageContent(label: label, sources: sources, now: now, calendar: calendar, locale: locale)
    }
}

extension View {
    /// Shows the missed dose page over this view while `request` is set. It grows in on the
    /// Surface open spring and shrinks away on Surface close; Reduce Motion cross-fades.
    func missedDosePage(_ request: Binding<MissedDosePageRequest?>) -> some View {
        modifier(MissedDosePagePresenter(request: request))
    }
}

extension EnvironmentValues {
    /// Opens the missed dose page over the whole app. The root sets it beside the presenter.
    /// A Home card calls it from its "Where to check" line, as `.card`; the pack menu and
    /// Settings call it as `.sheet` (board 3G).
    @Entry var openMissedDosePage: (MissedDosePageLabel, MissedDosePageRequest.Entrance) -> Void = { _, _ in }
}

private struct MissedDosePagePresenter: ViewModifier {
    @Binding var request: MissedDosePageRequest?
    @State private var shown: Shown?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Shown: Equatable {
        let id: UUID
        let entrance: MissedDosePageRequest.Entrance
        let content: MissedDosePageContent
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if let shown {
                    MissedDosePage(content: shown.content) { request = nil }
                        .id(shown.id)
                        .transition(transition(for: shown.entrance))
                        .zIndex(1)
                }
            }
            .onChange(of: request, initial: true) { _, new in
                let next = new.map { Shown(id: $0.id, entrance: $0.entrance, content: $0.content()) }
                withAnimation(animation(opening: next != nil)) { shown = next }
            }
    }

    /// Both entrances ride the Surface open and Surface close springs (`docs/design/MOTION.md`).
    private func transition(for entrance: MissedDosePageRequest.Entrance) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        switch entrance {
        case .card:
            return .asymmetric(
                insertion: .scale(scale: 0.92).combined(with: .opacity),
                removal: .scale(scale: 0.94).combined(with: .opacity)
            )
        case .sheet:
            return .move(edge: .bottom)
        }
    }

    private func animation(opening: Bool) -> Animation {
        if reduceMotion { return .easeInOut(duration: 0.25) }
        return PillieMotion.animation(for: opening ? .surfaceOpen : .surfaceClose)
    }
}
