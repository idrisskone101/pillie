import os
import SwiftUI

/// Every plant fully grown, drawn by the engine once per display scale and kept (the board's
/// `th-<kind>` pictures). A picture is drawn when something first asks for it, one a frame, so
/// opening the seed menu never waits on the plants.
@MainActor
@Observable
final class SeedPictures {
    static let shared = SeedPictures()

    struct Picture {
        let image: Image
        /// As drawn, in points, cut to the plant.
        let size: CGSize
    }

    private struct Key: Hashable {
        let kind: PlantKind
        let scale: CGFloat
    }

    private var drawn: [Key: Picture] = [:]
    @ObservationIgnored private var waiting: [Key] = []
    @ObservationIgnored private var failed: Set<Key> = []
    @ObservationIgnored private var drawing: Task<Void, Never>?

    /// The reach of the tallest, widest plant around its soil point, in rig units (`GardenScene`'s box).
    private static let plantBox = CGRect(x: -190, y: -300, width: 380, height: 340)
    /// Points per rig unit, so the tallest plants come out about as tall as a tile's picture.
    private static let rigScale = 0.22
    private static let log = Logger(subsystem: "com.idrisskone.pillie", category: "garden")

    func picture(of kind: PlantKind, scale: CGFloat) -> Picture? {
        drawn[Key(kind: kind, scale: scale)]
    }

    func request(_ kind: PlantKind, scale: CGFloat) {
        let key = Key(kind: kind, scale: scale)
        guard drawn[key] == nil, !failed.contains(key), !waiting.contains(key) else { return }
        waiting.append(key)
        guard drawing == nil else { return }
        drawing = Task { [weak self] in
            while let self, !self.waiting.isEmpty {
                guard (try? await Task.sleep(for: .milliseconds(16))) != nil else { break }
                let key = self.waiting.removeFirst()
                if let picture = Self.draw(key) {
                    self.drawn[key] = picture
                } else {
                    self.failed.insert(key)
                }
            }
            self?.drawing = nil
        }
    }

    private static func draw(_ key: Key) -> Picture? {
        let rig: PlantRig
        do {
            rig = try PlantRig(kind: key.kind, parts: PlantParts.bundled(), growth: 4, dryness: 0)
        } catch {
            log.error("No seed menu picture of \(key.kind.rawValue, privacy: .public): \(String(describing: error), privacy: .public)")
            return nil
        }
        let scale = rigScale
        let placement = RigPlacement(
            soil: Vec2(x: -plantBox.minX * scale, y: -plantBox.minY * scale),
            scale: scale,
            potWidth: GardenLayout.potWidth * scale / GardenLayout.plantScale,
            shelfY: -plantBox.minY * scale
        )
        let renderer = ImageRenderer(
            content: Canvas { context, _ in PlantPainter.draw(rig, at: placement, in: &context) }
                .frame(width: plantBox.width * scale, height: plantBox.height * scale)
        )
        renderer.scale = key.scale
        guard let image = renderer.cgImage, let plant = trimmed(image) else {
            log.error("No seed menu picture of \(key.kind.rawValue, privacy: .public) at scale \(key.scale)")
            return nil
        }
        return Picture(
            image: Image(decorative: plant, scale: key.scale),
            size: CGSize(width: CGFloat(plant.width) / key.scale, height: CGFloat(plant.height) / key.scale)
        )
    }

    /// The picture cut to what was drawn on it. Nil when nothing was.
    private static func trimmed(_ image: CGImage) -> CGImage? {
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let copied = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard copied else { return nil }
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where pixels[(y * width + x) * 4 + 3] > 8 {
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        return image.cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))
    }
}

/// One plant fully grown, standing on the bottom edge of `box`: no larger than drawn, and shrunk to
/// fit (`.tile .pic img`, `.spk .bl`). Empty until the engine has drawn it.
struct SeedPicture: View {
    let kind: PlantKind
    let box: CGSize

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let picture = SeedPictures.shared.picture(of: kind, scale: displayScale)
        ZStack(alignment: .bottom) {
            if let picture {
                picture.image
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: min(box.width, picture.size.width), maxHeight: min(box.height, picture.size.height))
                    .transition(.opacity)
            }
        }
        .frame(width: box.width, height: box.height, alignment: .bottom)
        .animation(PillieMotion.animation(for: .quick), value: picture != nil)
        .onAppear { SeedPictures.shared.request(kind, scale: displayScale) }
        .onChange(of: kind) { SeedPictures.shared.request(kind, scale: displayScale) }
        .accessibilityHidden(true)
    }
}
