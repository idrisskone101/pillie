import SwiftData
import SwiftUI

/// The Garden tab with no Pillie Plus: the same header, the wall exactly as she left it, still
/// and dimmed, and one line that sends her to `PlusUpsellSheet`.
struct GardenLockedView: View {
    @Environment(GardenStore.self) private var gardenStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.displayScale) private var displayScale
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var scene = GardenScene()
    @State private var layout = GardenLayout.empty
    @State private var showUpsell = false

    private var garden: Garden { gardenStore.garden }
    private var isRunning: Bool { gardenStore.isShowing && scenePhase == .active }

    var body: some View {
        VStack(spacing: 0) {
            GardenHeader(seeds: garden.seeds)
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.top, PillieTheme.tabRootTopPadding)
                .padding(.bottom, 10)
            wall
            card
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 14)
        }
        .padding(.bottom, TabCapsuleLayout.barHeight)
        .background(PillieTheme.bg.ignoresSafeArea())
        .onChange(of: isRunning, initial: true) {
            scene.configure(displayScale: displayScale, calmMotion: true)
            if isRunning { scene.start() } else { scene.stop() }
        }
        .onChange(of: garden, initial: true) { scene.adopt(garden, layout: layout) }
        .onChange(of: layout) { scene.adopt(garden, layout: layout) }
        .sheet(isPresented: $showUpsell) {
            PlusUpsellSheet(content: .garden)
                .presentationDetents([
                    dynamicTypeSize.isAccessibilitySize ? .large : .height(PlusUpsellSheet.compactPresentationHeight),
                ])
                .presentationDragIndicator(.hidden)
                .presentationBackground(PillieTheme.bg)
        }
    }

    /// Her own wall, resting at the bottom the way the real one does, still and unreachable.
    private var wall: some View {
        GeometryReader { area in
            let shelvesInView = layout.shelvesInView(atOffset: layout.maxOffset)
            GardenSceneView(scene: scene, garden: garden, layout: layout, shelvesInView: shelvesInView, marks: SeedPotMarks(), perform: { _, _ in }, onShelfTap: {})
                .frame(width: layout.width, height: layout.height)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .clipped()
                .onChange(of: GardenLayout(width: area.size.width, shelves: garden.shelves, hasLockedShelf: false, viewport: area.size.height), initial: true) { _, next in
                    layout = next
                    scene.scrolled(to: next.maxOffset)
                }
        }
        .environment(\.layoutDirection, .leftToRight)
        .saturation(0.25)
        .opacity(0.5)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var card: some View {
        VStack(spacing: 14) {
            Text(GardenCopy.text("garden.locked.line", locale: locale))
                .font(.pillie(14, weight: .medium))
                .foregroundStyle(PillieTheme.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("gardenLockedLine")

            Button {
                showUpsell = true
            } label: {
                Text(PillieLocalization.string("paywall.action.upgrade", table: "Commerce", locale: locale))
            }
            .buttonStyle(.pillieDark)
            .accessibilityIdentifier("gardenLockedButton")
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(PillieTheme.cardWhite)
                .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
        }
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(PillieTheme.listLine, lineWidth: 1))
    }
}

/// The Garden tab's pane: the real wall normally, the locked screen with no Pillie Plus.
/// With the garden off there is no tab, so `.off` never draws.
struct GardenTab: View {
    @Environment(GardenStore.self) private var gardenStore

    var body: some View {
        switch gardenStore.access {
        case .locked: GardenLockedView()
        case .open, .off: GardenView()
        }
    }
}

#Preview {
    GardenLockedView()
        .environment(PillStore.previewStore())
        .environment(GardenStore())
        .modelContainer(PillStore.previewContainer)
}
