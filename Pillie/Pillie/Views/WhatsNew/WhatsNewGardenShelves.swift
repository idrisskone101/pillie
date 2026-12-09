//
//  WhatsNewGardenShelves.swift
//  Pillie
//

import os
import SwiftUI

/// Shelves of grown plants in pots: the garden's own board, pots and plants, two or four pots
/// across. The picture is empty until `WhatsNewGardenPictures` has drawn it, then fades in.
struct WhatsNewGardenShelves: View {
    let width: CGFloat
    let rows: Int

    @Environment(\.displayScale) private var displayScale

    private var subject: WhatsNewGardenPictures.Subject {
        WhatsNewGardenPictures.Subject(width: width, rows: rows, displayScale: displayScale)
    }

    var body: some View {
        let picture = WhatsNewGardenPictures.shared.picture(of: subject)
        Color.clear
            .frame(width: subject.size.width, height: subject.size.height)
            .overlay {
                if let picture {
                    picture.resizable().transition(.opacity)
                }
            }
            .animation(PillieMotion.animation(for: .quick), value: picture != nil)
            .frame(width: width, alignment: .leading)
            // The picture is a drawing of the wall, so it reads left to right in every language.
            .environment(\.layoutDirection, .leftToRight)
            .onAppear { WhatsNewGardenPictures.shared.request(subject) }
            .onChange(of: subject) { WhatsNewGardenPictures.shared.request(subject) }
            .accessibilityHidden(true)
            .accessibilityIdentifier("whatsNewGardenShelves")
    }
}

/// The pictures behind `WhatsNewGardenShelves`, drawn by the plant engine once per size and kept,
/// as `SeedPictures` keeps its tiles. A plant is built a frame, then the shelves are drawn in one
/// pass, so the panel opens without waiting on any of it and never runs a plant.
@MainActor
@Observable
final class WhatsNewGardenPictures {
    static let shared = WhatsNewGardenPictures()

    struct Subject: Hashable {
        let width: CGFloat
        let rows: Int
        let displayScale: CGFloat

        /// One row of plants a shelf, top shelf first. A narrow tile shows the first two of each.
        private static let plants: [[PlantKind]] = [
            [.sunflower, .tomato, .tulip, .lavender],
            [.rose, .strawberry, .daisy, .basil],
            [.marigold, .bluebell, .chili, .daffodil],
        ]
        /// A pot's share of the wall's board, in board pixels.
        private static let slot = (GardenLayout.boardPhoneWidth - 2 * GardenLayout.margin) / CGFloat(Garden.potsPerShelf)
        /// Room above the top shelf for its tallest plant, in board pixels.
        private static let headroom: CGFloat = 30

        var columns: Int { width > 260 ? 4 : 2 }

        /// Board pixels to points, never larger than the wall draws them.
        fileprivate var unit: CGFloat { min(1, width / (CGFloat(columns) * Self.slot)) }

        var size: CGSize {
            CGSize(
                width: CGFloat(columns) * Self.slot * unit,
                height: (Self.headroom + CGFloat(rows) * GardenLayout.pitch + GardenLayout.below) * unit
            )
        }

        fileprivate var kinds: [PlantKind] {
            (0..<rows).flatMap { Self.plants[$0 % Self.plants.count].prefix(columns) }
        }

        /// The board as long as its pots and as thick as the wall's.
        fileprivate func plank(row: Int) -> CGRect {
            let height = (GardenLayout.boardPhoneWidth - 2 * GardenLayout.margin) * GardenLayout.Board.aspect * unit
            let bottom = (Self.headroom + CGFloat(row + 1) * GardenLayout.pitch) * unit
            return CGRect(x: 0, y: bottom - height * GardenLayout.squash, width: size.width, height: height)
        }

        fileprivate func pot(row: Int, column: Int) -> CGRect {
            let plank = plank(row: row)
            let surface = plank.minY + plank.height * GardenLayout.Board.surface * GardenLayout.squash
            let width = GardenLayout.potWidth * unit
            let height = width * GardenLayout.Pot.aspect
            let center = (CGFloat(column) + 0.5) * Self.slot * unit
            return CGRect(x: center - width / 2, y: surface - height * GardenLayout.Pot.foot, width: width, height: height)
        }

        fileprivate func placement(row: Int, column: Int) -> RigPlacement {
            let pot = pot(row: row, column: column)
            let plank = plank(row: row)
            return RigPlacement(
                soil: Vec2(x: Double(pot.midX), y: Double(pot.minY + pot.height * GardenLayout.Pot.soil)),
                scale: Double(GardenLayout.plantScale * unit),
                potWidth: Double(pot.width),
                shelfY: Double(plank.minY + plank.height * GardenLayout.Board.surface * GardenLayout.squash)
            )
        }

        /// Top shelf first, so a tall plant stands in front of the board above it.
        fileprivate func draw(_ rigs: [PlantRig], in context: inout GraphicsContext) {
            for row in 0..<rows {
                let pots = (0..<columns).map { pot(row: row, column: $0) }
                GardenShelfPainter.drawShelf(
                    plank(row: row), squash: GardenLayout.squash,
                    pots: pots.map(\.midX), potWidth: GardenLayout.potWidth * unit, in: &context
                )
                for (column, pot) in pots.enumerated() {
                    let rig = rigs[row * columns + column]
                    GardenShelfPainter.drawPot(pot, in: &context)
                    GardenShelfPainter.drawSoil(of: pot, dryness: rig.dryness, wet: rig.wet, in: &context)
                    PlantPainter.draw(rig, at: placement(row: row, column: column), in: &context)
                }
            }
        }
    }

    private var drawn: [Subject: Image] = [:]
    @ObservationIgnored private var waiting: [Subject] = []
    @ObservationIgnored private var failed: Set<Subject> = []
    @ObservationIgnored private var drawing: Task<Void, Never>?

    private static let log = Logger(subsystem: "com.idrisskone.pillie", category: "garden")

    func picture(of subject: Subject) -> Image? { drawn[subject] }

    func request(_ subject: Subject) {
        guard subject.width > 0, subject.rows > 0 else { return }
        guard drawn[subject] == nil, !failed.contains(subject), !waiting.contains(subject) else { return }
        waiting.append(subject)
        guard drawing == nil else { return }
        drawing = Task { [weak self] in
            while let self, let subject = self.waiting.first {
                if let picture = await Self.draw(subject) {
                    self.drawn[subject] = picture
                } else {
                    self.failed.insert(subject)
                }
                self.waiting.removeFirst()
            }
            self?.drawing = nil
        }
    }

    private static func draw(_ subject: Subject) async -> Image? {
        var rigs: [PlantRig] = []
        for kind in subject.kinds {
            guard (try? await Task.sleep(for: .milliseconds(16))) != nil else { return nil }
            do {
                rigs.append(try PlantRig(kind: kind, parts: PlantParts.bundled(), growth: 4, dryness: 0))
            } catch {
                log.error("No What's New picture of \(kind.rawValue, privacy: .public): \(String(describing: error), privacy: .public)")
                return nil
            }
        }
        guard (try? await Task.sleep(for: .milliseconds(16))) != nil else { return nil }
        let renderer = ImageRenderer(
            content: Canvas { context, _ in subject.draw(rigs, in: &context) }
                .frame(width: subject.size.width, height: subject.size.height)
        )
        renderer.scale = subject.displayScale
        guard let picture = renderer.cgImage else {
            log.error("No What's New picture of the garden, \(subject.width) wide")
            return nil
        }
        return Image(decorative: picture, scale: subject.displayScale)
    }
}
