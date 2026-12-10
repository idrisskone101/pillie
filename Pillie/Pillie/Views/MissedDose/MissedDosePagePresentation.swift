import SwiftUI

/// What opens the missed dose page. The country is read fresh on each open, so a move or a
/// region change shows up the next time.
struct MissedDosePageRequest: Equatable, Identifiable {
    let label: MissedDosePageLabel
    /// `live` reads the storefront, then the region. A debug link pins it.
    var country: CountryChoice = .live
    let id = UUID()

    enum CountryChoice: Equatable {
        case live
        case pinned(String?)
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
    /// Opens the missed dose page from anywhere under `missedDosePage(_:)`. The overlay is
    /// bounded by the view it modifies, so a card inside Home cannot host it itself.
    @Entry var openMissedDosePage: (MissedDosePageLabel) -> Void = { _ in }
}

private struct MissedDosePagePresenter: ViewModifier {
    @Binding var request: MissedDosePageRequest?
    @State private var shown: Shown?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Shown: Equatable {
        let id: UUID
        let content: MissedDosePageContent
    }

    func body(content: Content) -> some View {
        content
            .environment(\.openMissedDosePage, { request = MissedDosePageRequest(label: $0) })
            .overlay {
                if let shown {
                    MissedDosePage(content: shown.content) { request = nil }
                        .id(shown.id)
                        .transition(reduceMotion
                            ? .opacity
                            : .asymmetric(
                                insertion: .scale(scale: 0.92).combined(with: .opacity),
                                removal: .scale(scale: 0.94).combined(with: .opacity)
                            ))
                        .zIndex(1)
                }
            }
            .onChange(of: request, initial: true) { _, new in
                let next = new.map { Shown(id: $0.id, content: $0.content()) }
                withAnimation(animation(opening: next != nil)) { shown = next }
            }
    }

    private func animation(opening: Bool) -> Animation {
        if reduceMotion { return .easeInOut(duration: 0.25) }
        return PillieMotion.animation(for: opening ? .surfaceOpen : .surfaceClose)
    }
}
