//
//  WhatsNewPresentation.swift
//  Pillie
//

import SwiftUI

/// A panel on its way up, and who asked for it.
struct WhatsNewPresentation: Identifiable, Equatable {
    enum Source: Equatable {
        /// The first open after an update. Dismissing marks the version seen.
        case launch
        /// Reopened from Settings: reads Done and leaves seen state alone.
        case settings
        #if DEBUG
        /// A QA deep link: reads Continue and leaves seen state alone.
        case preview
        #endif
    }

    let release: WhatsNewRelease
    let source: Source

    var id: AppVersion { release.version }
}

extension Notification.Name {
    /// Object: the `PillieTab` to open. `MainTabView` switches to it.
    static let pillieOpenTab = Notification.Name("pillieOpenTab")
}

extension View {
    /// Presents the panel: a full-screen cover, or a short sheet when the
    /// release has notes alone. Dismissing a launch panel marks it seen, and a
    /// tile's destination opens once the panel is gone.
    func whatsNewPanel(_ presentation: Binding<WhatsNewPresentation?>) -> some View {
        modifier(WhatsNewPanelPresenter(presentation: presentation))
    }
}

private struct WhatsNewPanelPresenter: ViewModifier {
    @Binding var presentation: WhatsNewPresentation?
    @State private var closing: WhatsNewPresentation?
    @State private var route: WhatsNewFeature.Destination?

    func body(content: Content) -> some View {
        content
            .fullScreenCover(item: presented(asSheet: false), onDismiss: finish) { panel($0) }
            .sheet(item: presented(asSheet: true), onDismiss: finish) { panel($0) }
    }

    private func panel(_ shown: WhatsNewPresentation) -> some View {
        WhatsNewPanel(release: shown.release, closesWithDone: shown.source == .settings) { destination in
            route = destination
            close()
        }
    }

    private func presented(asSheet: Bool) -> Binding<WhatsNewPresentation?> {
        Binding(
            get: {
                presentation.flatMap { WhatsNewLayout.make(for: $0.release).isSheet == asSheet ? $0 : nil }
            },
            set: { newValue in
                if newValue == nil { close() }
            }
        )
    }

    private func close() {
        guard presentation != nil else { return }
        closing = presentation
        presentation = nil
    }

    private func finish() {
        defer {
            closing = nil
            route = nil
        }
        if closing?.source == .launch {
            WhatsNewSeenVersion.markSeen(WhatsNewSeenVersion.current())
        }
        guard let route else { return }
        switch route {
        case .history:
            NotificationCenter.default.post(name: .pillieOpenTab, object: PillieTab.history)
        case .settings:
            NotificationCenter.default.post(name: .pillieOpenTab, object: PillieTab.settings)
        case .garden:
            NotificationCenter.default.post(
                name: .pillieOpenTab,
                object: PillieTab.garden,
                userInfo: [GardenEvent.OpenSource.userInfoKey: GardenEvent.OpenSource.whatsNew]
            )
        case .reminderSound:
            SettingsPendingDestination.request(.reminderSound)
        case .missedDose:
            SettingsPendingDestination.request(.missedDose)
        }
    }
}
