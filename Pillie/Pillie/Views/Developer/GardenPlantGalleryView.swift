#if DEBUG
import SwiftUI

/// `pillie://debug/plants?plant=tomato&stage=4&dry=2`: any plant at any stage and condition, on a pot.
/// `pillie://debug/plants?sheet=2` puts a batch of 24 plants on one screen instead (1, 2 or 3), at that stage and condition.
/// A finger bends it, the shears cut it, and Water rains on it, which also grows back what was cut.
/// The strip under the pot is one row of the board "Every plant, every state": the five stages, then
/// the four conditions a grown plant passes through.
struct GardenPlantGalleryView: View {
    struct Route: Identifiable {
        var kind = PlantKind.daisy
        var stage = GardenPlantGalleryPot.stages.count - 1
        var dryness = 0
        var batch: Int?
        var id: String { "\(kind.rawValue)-\(stage)-\(dryness)-\(batch ?? 0)" }

        init() {}

        init(url: URL) {
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? { query.first { $0.name == name }?.value }
            kind = value("plant").flatMap(PlantKind.init(rawValue:)) ?? .daisy
            stage = value("stage").flatMap(Int.init).map { min(max($0, 0), GardenPlantGalleryPot.stages.count - 1) } ?? GardenPlantGalleryPot.stages.count - 1
            batch = value("sheet").flatMap(Int.init).flatMap { GardenPlantGallerySheet.batches.indices.contains($0 - 1) ? $0 : nil }
            dryness = value("dry").flatMap(Int.init).map { min(max($0, 0), GardenPlantGalleryPot.conditions.count - 1) } ?? 0
        }
    }

    private enum Tool: String, CaseIterable {
        case finger = "Finger"
        case shears = "Shears"
    }

    @State private var kind: PlantKind
    @State private var stage: Int
    @State private var dryness: Int
    private let batch: Int?
    @State private var tool = Tool.finger
    @State private var resting = false
    @State private var pot = GardenPlantGalleryPot()
    @State private var lastTouch: CGPoint?
    @Environment(\.dismiss) private var dismiss

    init(route: Route) {
        _kind = State(initialValue: route.kind)
        _stage = State(initialValue: route.stage)
        _dryness = State(initialValue: route.dryness)
        batch = route.batch
    }

    var body: some View {
        if let batch {
            GardenPlantGallerySheet(batch: batch, state: .init(stage: stage, dryness: dryness))
        } else {
            onePlant
        }
    }

    private var onePlant: some View {
        VStack(spacing: 16) {
            VStack(spacing: 16) {
                // The pot stays out of the scroll view, so a drag on it is always a finger on the plant.
                Picker(selection: $kind) {
                    ForEach(PlantRecipe.drawn, id: \.self) { kind in
                        Text(verbatim: kind.rawValue.capitalized).tag(kind)
                    }
                } label: {
                    Text(verbatim: "Plant")
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("plantGalleryKind")
                plant
            }
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .padding(.top, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    picker("plantGalleryStage", selection: $stage, options: Array(GardenPlantGalleryPot.stages.indices)) {
                        GardenPlantGalleryPot.stages[$0]
                    }
                    picker("plantGalleryCondition", selection: $dryness, options: Array(GardenPlantGalleryPot.conditions.indices)) {
                        GardenPlantGalleryPot.conditions[$0]
                    }
                    HStack(spacing: 12) {
                        picker("plantGalleryTool", selection: $tool, options: Tool.allCases, title: \.rawValue)
                        Button {
                            pot.rain()
                            resting = false
                        } label: {
                            Text(verbatim: "Water")
                                .font(.pillie(15, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 18)
                                .frame(height: 32)
                                .background(Capsule().fill(PillieTheme.textPrimary))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("plantGalleryWater")
                    }
                    Text(verbatim: "Every state")
                        .font(.pillie(14, weight: .semibold))
                        .foregroundStyle(PillieTheme.textMuted)
                    GardenPlantGalleryStrip(kind: kind) { state in
                        stage = state.stage
                        dryness = state.dryness
                    }
                }
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.top, 8)
                .padding(.bottom, PillieTheme.scrollBottomPaddingDefault)
            }
        }
        .background(PillieTheme.bg.ignoresSafeArea())
        .navigationTitle(Text(verbatim: "Plants"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    dismiss()
                } label: {
                    Text(verbatim: "Done")
                }
            }
        }
        .task(id: Route.key(kind, stage, dryness)) {
            pot.show(kind, stage: stage, dryness: dryness)
            resting = false
        }
        .task {
            while !Task.isCancelled {
                if pot.isResting != resting { resting = pot.isResting }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    /// The pot. The clock stops while the plant rests, the way a shelf of the garden does.
    private var plant: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: resting)) { timeline in
            Canvas { context, size in
                pot.advance(to: timeline.date, size: size)
                pot.draw(in: &context, size: size)
            }
        }
        .frame(height: GardenPlantGalleryPot.height)
        .background(PillieTheme.cardWhite, in: .rect(cornerRadius: PillieTheme.cardRadius))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    resting = false
                    switch tool {
                    case .finger:
                        pot.touch(at: drag.location, velocity: CGVector(dx: drag.velocity.width, dy: drag.velocity.height))
                    case .shears:
                        pot.cut(from: lastTouch ?? drag.location, to: drag.location, speed: drag.velocity.width)
                    }
                    lastTouch = drag.location
                }
                .onEnded { _ in
                    pot.liftFinger()
                    lastTouch = nil
                }
        )
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "\(kind.rawValue), \(GardenPlantGalleryPot.stages[stage]), \(GardenPlantGalleryPot.conditions[dryness])"))
        .accessibilityValue(Text(verbatim: resting ? "Resting" : "Moving"))
        .accessibilityIdentifier("plantGalleryPot")
    }

    private func picker<Option: Hashable>(
        _ id: String, selection: Binding<Option>, options: [Option], title: @escaping (Option) -> String
    ) -> some View {
        Picker(selection: selection) {
            ForEach(options, id: \.self) { option in
                Text(verbatim: title(option)).tag(option)
            }
        } label: {
            Text(verbatim: id)
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier(id)
    }
}

private extension GardenPlantGalleryView.Route {
    static func key(_ kind: PlantKind, _ stage: Int, _ dryness: Int) -> String {
        "\(kind.rawValue)-\(stage)-\(dryness)"
    }
}

/// The nine pots of one board row, stages over conditions. A tap puts that state on the big pot.
private struct GardenPlantGalleryStrip: View {
    let kind: PlantKind
    let onPick: (GardenPlantGalleryPot.BoardState) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 5), spacing: 12) {
            ForEach(GardenPlantGalleryPot.boardRow) { state in
                Button {
                    onPick(state)
                } label: {
                    VStack(spacing: 4) {
                        GardenPlantGalleryStill(kind: kind, state: state)
                        Text(verbatim: state.name)
                            .font(.pillie(11, weight: .semibold))
                            .foregroundStyle(PillieTheme.textMuted)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: state.name))
                .accessibilityIdentifier("plantGalleryState.\(state.id)")
            }
        }
        .accessibilityIdentifier("plantGalleryStates")
    }
}

/// One batch of plants in one state, five across like a shelf: one screenshot to hold against the board.
private struct GardenPlantGallerySheet: View {
    static let batches = [PlantRecipe.firstBatch, PlantRecipe.secondBatch, PlantRecipe.thirdBatch]

    let batch: Int
    let state: GardenPlantGalleryPot.BoardState

    private var kinds: [PlantKind] { PlantKind.allCases.filter { Self.batches[batch - 1][$0] != nil } }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 5), spacing: 6) {
            ForEach(kinds, id: \.self) { kind in
                VStack(spacing: 2) {
                    GardenPlantGalleryStill(kind: kind, state: state, height: 130, potWidth: 45)
                    Text(verbatim: kind.rawValue.capitalized)
                        .font(.pillie(10, weight: .semibold))
                        .foregroundStyle(PillieTheme.textMuted)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: kind.rawValue))
                .accessibilityIdentifier("plantGallerySheet.\(kind.rawValue)")
            }
        }
        .padding(.horizontal, 4)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(PillieTheme.bg.ignoresSafeArea())
        .navigationTitle(Text(verbatim: "\(state.name), batch \(batch)"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct GardenPlantGalleryStill: View {
    let kind: PlantKind
    let state: GardenPlantGalleryPot.BoardState
    let height: CGFloat
    @State private var pot: GardenPlantGalleryPot

    init(kind: PlantKind, state: GardenPlantGalleryPot.BoardState, height: CGFloat = 150, potWidth: CGFloat = 54) {
        self.kind = kind
        self.state = state
        self.height = height
        _pot = State(initialValue: GardenPlantGalleryPot(potWidth: potWidth))
    }

    var body: some View {
        Canvas { context, size in
            pot.show(kind, stage: state.stage, dryness: state.dryness)
            pot.draw(in: &context, size: size)
        }
        .frame(height: height)
    }
}
#endif
