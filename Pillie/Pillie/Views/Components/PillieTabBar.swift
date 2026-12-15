//
//  PillieTabBar.swift
//  Pillie
//

import SwiftUI
import SwiftData
import UIKit

/// The tabs in a floating capsule. `TabCapsuleView` paints the capsule,
/// the coral pill and the icons. `TabCapsuleTouchPad` takes the finger: a tap,
/// or a drag along the bar like the system tab bar. The buttons here are what
/// VoiceOver and the flows find.
struct PillieTabBar: View {
    /// In order. A change of tabs builds the bar again (`MainTabs`).
    let tabs: [PillieTab]
    let selectedTab: PillieTab
    let onSelect: (PillieTab, TabSelectionGesture) -> Void
    /// Tabs that show an unread pip on their icon. Owned by the caller so the
    /// bar stays ignorant of which feature is being announced.
    var badgedTabs: Set<PillieTab> = []
    var calmMotion: Bool
    var capsule: TabCapsuleControl
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: TabCapsuleLayout.tabGap) {
            ForEach(tabs, id: \.rawValue) { tab in
                Button {
                    onSelect(tab, .tap)
                } label: {
                    Color.clear
                        .frame(
                            width: TabCapsuleLayout.iconSize,
                            height: TabCapsuleLayout.iconSize
                        )
                        .overlay(alignment: .topTrailing) {
                            if badgedTabs.contains(tab) {
                                badgePip
                            }
                        }
                        .frame(
                            width: TabCapsuleLayout.tabSize.width,
                            height: TabCapsuleLayout.tabSize.height
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.label(locale: locale))
                .accessibilityIdentifier(tab.accessibilityIdentifier)
                .accessibilityAddTraits(selectedTab == tab ? .isSelected : [])
                .accessibilityHidden(capsule.isOutOfReach)
            }
        }
        .padding(TabCapsuleLayout.padding + TabCapsuleLayout.rim)
        // The pad covers the capsule and nothing else. Outside it, touches
        // reach the page underneath.
        .overlay {
            TabCapsuleTouch(capsule: capsule, tabs: tabs, onSelect: onSelect)
                .accessibilityHidden(true)
        }
        .padding(.top, TabCapsuleLayout.topInset)
        .padding(.bottom, TabCapsuleLayout.bottomInset)
        .frame(maxWidth: .infinity)
        .background {
            TabCapsule(
                tabs: tabs,
                selectedTab: selectedTab,
                calmMotion: calmMotion,
                control: capsule
            )
            .allowsHitTesting(false)
        }
        .animation(PillieMotion.animation(for: .quick), value: badgedTabs)
    }

    /// Sits on the icon's top-trailing corner, nudged outward so it reads as a
    /// badge rather than part of the glyph.
    private var badgePip: some View {
        Circle()
            .fill(PillieTheme.coral)
            .overlay {
                Circle()
                    .strokeBorder(PillieTheme.textPrimary, lineWidth: 1.5)
            }
            .frame(width: 8, height: 8)
            .offset(x: 4, y: -2)
            .accessibilityHidden(true)
            .transition(.opacity)
    }
}

enum PillieTab: Int, CaseIterable {
    case home
    case history
    case garden
    case settings

    func label(locale: Locale = PillieLocalization.appLocale) -> String {
        switch self {
        case .home:
            return PillieLocalization.string("today.navigation.title", locale: locale)
        case .garden:
            return PillieLocalization.string("garden.navigation.title", locale: locale)
        case .history:
            return PillieLocalization.string("history.navigation.title", locale: locale)
        case .settings:
            return PillieLocalization.string("settings.navigation.title", locale: locale)
        }
    }

    var glyph: PillieIcon.Glyph {
        switch self {
        case .home: .house
        case .garden: .pottedPlant
        case .history: .calendar
        case .settings: .sliders
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .home: "tabBarToday"
        case .garden: "tabBarGarden"
        case .history: "tabBarHistory"
        case .settings: "tabBarSettings"
        }
    }
}

/// How a tab was chosen on the bar.
enum TabSelectionGesture {
    case tap
    /// A finger carried the pill there. Each tab it crossed already ticked.
    case drag
}

/// The pane container starts the capsule's movement through this in the same
/// turn as the slide, so the pill does not wait on a later SwiftUI pass.
@MainActor
@Observable
final class TabCapsuleControl {
    @ObservationIgnored weak var view: TabCapsuleView?
    /// A screen of the pane itself is over the bar, which lets touches through to it.
    private(set) var isOutOfReach = false

    func select(position: Int, animated: Bool) {
        view?.select(index: position, animated: animated)
    }

    /// A screen grows over the capsule, or shrinks back off it (ENG-266).
    /// `fades` is for a screen inside a pane, which the capsule floats over: the capsule
    /// fades with calm motion too, and its tabs stop taking touches.
    func setCovered(_ covered: Bool, fades: Bool = false) {
        view?.setCovered(covered, fades: fades)
        if fades { isOutOfReach = covered }
    }
}

private struct TabCapsule: UIViewRepresentable {
    var tabs: [PillieTab]
    var selectedTab: PillieTab
    var calmMotion: Bool
    var control: TabCapsuleControl

    func makeUIView(context: Context) -> TabCapsuleView {
        let view = TabCapsuleView(
            style: style(in: context),
            glyphs: tabs.map(\.glyph)
        )
        control.view = view
        view.select(index: tabs.firstIndex(of: selectedTab) ?? 0, animated: false)
        return view
    }

    // The control is not pointed at `view` here: when the tabs change, the bar being replaced
    // still gets a last update after its replacement is made, and would take the control back.
    func updateUIView(_ view: TabCapsuleView, context: Context) {
        view.adopt(style(in: context))
    }

    private func style(in context: Context) -> TabCapsuleView.Style {
        TabCapsuleView.Style(
            layout: TabCapsuleLayout(
                tabCount: tabs.count,
                isRightToLeft: context.environment.layoutDirection == .rightToLeft
            ),
            reduceTransparency: context.environment.accessibilityReduceTransparency,
            calmMotion: calmMotion
        )
    }
}

/// The tab bar and its panes. Turning the garden on or off in a Debug build changes the
/// tabs, so the whole screen is built again.
struct MainTabView: View {
    #if DEBUG
    @AppStorage(GardenSwitch.storageKey) private var gardenIsOn = true
    #endif

    var body: some View {
        #if DEBUG
        MainTabs().id(gardenIsOn)
        #else
        MainTabs()
        #endif
    }
}

private struct MainTabs: View {
    @State private var selectedTab: PillieTab = .home
    @State private var tabCapsule = TabCapsuleControl()
    @State private var garden = GardenSwitch.isOn ? GardenStore() : nil
    @AppStorage(HistoryDiscoveryAnnouncement.storageKey) private var historyDiscoveryDismissed = false
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(PillStore.self) private var store
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.reviewAsk) private var reviewAsk
    private let performanceTier = PerformanceTier.current

    /// The garden's tab shows unless the garden is off. A locked garden keeps it.
    private var tabs: [PillieTab] {
        (garden?.access ?? .off) == .off ? PillieTab.allCases.filter { $0 != .garden } : PillieTab.allCases
    }

    /// The day Home is on screen, nil while another tab or the background hides it.
    private var homeShownOn: Date? {
        selectedTab == .home && scenePhase == .active ? store.today : nil
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Every pane stays alive inside a UIKit container so a tab switch
            // never rebuilds a screen, and the slide itself is a Core Animation
            // transform — committed once, interpolated off the main thread.
            TabPaneContainer(
                tabs: tabs,
                selectedTab: selectedTab,
                crossfades: crossfadesTabs,
                duration: tabTransitionDuration,
                onEdgeSwipe: navigateTab(by:),
                onTransitionStart: { [tabs] tab, _, animated in
                    tabCapsule.select(position: tabs.firstIndex(of: tab) ?? 0, animated: animated)
                },
                makePane: pane(for:)
            )
            // Full-bleed so UIKit hands each pane its real safe-area insets and the
            // slide carries the status-bar band along with the content.
            .ignoresSafeArea()

            PillieTabBar(
                tabs: tabs,
                selectedTab: selectedTab,
                onSelect: { tab, gesture in switchTab(to: tab, ticks: gesture == .tap) },
                badgedTabs: historyDiscoveryDismissed ? [] : [.history],
                calmMotion: crossfadesTabs,
                capsule: tabCapsule
            )
            // The capsule takes its icons once, so a garden hidden or shown again builds a new bar.
            .id(tabs)
            .allowsHitTesting(!tabCapsule.isOutOfReach)
            .accessibilityHidden(tabCapsule.isOutOfReach)
        }
        .background(PillieTheme.bg.ignoresSafeArea())
        .background { if let garden { GardenFollower(garden: garden) } }
        .ignoresSafeArea(.container, edges: .bottom)
        .onChange(of: selectedTab, initial: true) { garden?.isShowing = selectedTab == .garden }
        .onChange(of: homeShownOn, initial: true) { if homeShownOn != nil { garden?.saw(.homeCard) } }
        .onChange(of: scenePhase) { if scenePhase == .active, selectedTab == .garden { garden?.saw(.tab(.tab)) } }
        .onChange(of: tabs) { if !tabs.contains(selectedTab) { selectedTab = .home } }
        .onChange(of: garden?.garden.coveredDays, initial: true) { old, new in
            store.canCoveredDays = new ?? []
            if (new?.count ?? 0) > (old?.count ?? 0) {
                StreakChangeReport.record(store, reason: .wateringCan)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .pillieOpenTab)) { note in
            guard let tab = note.object as? PillieTab, tabs.contains(tab) else { return }
            switchTab(to: tab, from: note.userInfo?[GardenEvent.OpenSource.userInfoKey] as? GardenEvent.OpenSource ?? .tab)
        }
        #if DEBUG
        .onAppear(perform: showPendingGarden)
        .onReceive(NotificationCenter.default.publisher(for: .pillieDebugGarden)) { _ in showPendingGarden() }
        #endif
        #if DEBUG || PILLIE_FRAME_PROBE
        .task {
            TabSwitchFrameProbe.shared.startWatch()
            if TabSwitchFrameProbe.isLoopRequested {
                await TabSwitchFrameProbe.shared.runLoop { switchTab(to: $0) }
                return
            }
            if TabSwitchFrameProbe.isCalendarLoopRequested {
                try? await Task.sleep(for: .seconds(2))
                switchTab(to: .history)
                try? await Task.sleep(for: .seconds(1))
                await TabSwitchFrameProbe.shared.runCalendarLoop { delta in
                    NotificationCenter.default.post(
                        name: .pillieMeasureNavigateMonth,
                        object: nil,
                        userInfo: ["delta": delta]
                    )
                }
                return
            }
            if TabSwitchFrameProbe.isFoldLoopRequested {
                try? await Task.sleep(for: .seconds(2))
                switchTab(to: .history)
                try? await Task.sleep(for: .seconds(1))
                await TabSwitchFrameProbe.shared.runFoldLoop { action in
                    NotificationCenter.default.post(
                        name: .pillieHistoryFold,
                        object: nil,
                        userInfo: ["action": action]
                    )
                }
                return
            }
            if TabSwitchFrameProbe.isShakeLoopRequested {
                await TabSwitchFrameProbe.shared.runShakeLoop()
                return
            }
            if TabSwitchFrameProbe.isHomeScrollLoopRequested {
                await TabSwitchFrameProbe.shared.runScrollLoop("home")
                return
            }
            #if DEBUG
            if TabSwitchFrameProbe.isGardenScrollLoopRequested, let wall = URL(string: "pillie://debug/garden?full=1") {
                GardenStore.open(GardenDebugLink(wall), today: DayStamp(store.today))
                await TabSwitchFrameProbe.shared.runScrollLoop("garden", settle: .seconds(15), under: CGPoint(x: 200, y: 400))
                return
            }
            #endif
            if TabSwitchFrameProbe.isIdleProbeRequested {
                await TabSwitchFrameProbe.shared.runIdleWindow()
            }
        }
        #endif
    }

    #if DEBUG
    private func showPendingGarden() {
        guard let garden, let request = GardenStore.pendingDebug else { return }
        GardenStore.pendingDebug = nil
        garden.take(request)
        if tabs.contains(.garden) { switchTab(to: .garden) }
    }
    #endif

    /// Each pane is hosted in its own `UIHostingController`, which does not inherit
    /// the SwiftUI environment from this hierarchy, so the app-level values the
    /// panes depend on are re-applied here. The bottom safe area is dropped to
    /// match the container's `ignoresSafeArea`; the tab capsule floats over it.
    private func pane(for tab: PillieTab) -> AnyView {
        AnyView(
            paneContent(for: tab)
                .ignoresSafeArea(.container, edges: .bottom)
                .font(.pillieBody())
                .environment(\.tabCapsule, tabCapsule)
                .environment(\.reviewAsk, reviewAsk)
                .environment(store)
                .environment(garden)
                .modelContainer(modelContext.container)
        )
    }

    @ViewBuilder
    private func paneContent(for tab: PillieTab) -> some View {
        switch tab {
        case .home: HomeView()
        case .garden: GardenTab()
        case .history: HistoryView()
        case .settings: SettingsView()
        }
    }

    // MARK: - Tab Slide Transition

    /// Crossfade instead of sliding when motion should stay minimal.
    private var crossfadesTabs: Bool {
        performanceTier == .constrained || accessibilityReduceMotion
    }

    private var tabTransitionDuration: TimeInterval {
        performanceTier == .constrained ? 0.16 : 0.25
    }

    private func switchTab(to target: PillieTab, ticks: Bool = true, from source: GardenEvent.OpenSource = .tab) {
        guard target != selectedTab else { return }
        #if DEBUG || PILLIE_FRAME_PROBE
        TabSwitchFrameProbe.shared.beginTransition(
            label: "\(selectedTab)->\(target)",
            duration: tabTransitionDuration
        )
        #endif
        // No withAnimation: the container animates the switch in Core Animation.
        selectedTab = target
        if ticks { InteractionFeedback.live.perform(.tabChange) }
        ProductAnalyticsTelemetry.live.mainTabSelected(target.analyticsTab)
        if target == .garden { garden?.saw(.tab(source)) }
    }

    // MARK: - Edge Swipe

    private func navigateTab(by offset: Int) {
        let allTabs = tabs
        guard !tabCapsule.isOutOfReach, let idx = allTabs.firstIndex(of: selectedTab) else { return }
        let newIndex = idx + offset
        guard allTabs.indices.contains(newIndex) else { return }
        switchTab(to: allTabs[newIndex])
    }
}

private extension PillieTab {
    var analyticsTab: ProductAnalyticsTelemetry.MainTab {
        switch self {
        case .home: return .today
        case .garden: return .garden
        case .history: return .history
        case .settings: return .settings
        }
    }
}

#Preview {
    MainTabView()
        .environment(PillStore.previewStore())
        .environment(AppLanguagePreference())
        .modelContainer(PillStore.previewContainer)
}
