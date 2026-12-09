import Foundation

/// The vector parts plants are drawn from, decoded once from `GardenParts.json`.
struct PlantParts: Sendable {
    private let table: [PlantPart]

    init(data: Data) throws {
        let raw = try JSONDecoder().decode([String: RawPart].self, from: data)
        table = try PartName.allCases.map { name in
            guard let part = raw[name.key] else { throw PlantPartsError.missingPart(name.key) }
            return try PlantPart(name: name.key, raw: part)
        }
    }

    init(contentsOf url: URL) throws {
        try self.init(data: Data(contentsOf: url))
    }

    subscript(name: PartName) -> PlantPart { table[name.rawValue] }
}

enum PartName: Int, CaseIterable, Sendable {
    case centre, petalA, petalB, petalC, petalD, sepalA, sepalB, stemleaf
    case tbody, calyx, tl1, tl2, tl3, tl4, tbud, tflower
    case leafA, leafB, leafC, sprout

    var key: String {
        switch self {
        case .centre: "centre"
        case .petalA: "petalA"
        case .petalB: "petalB"
        case .petalC: "petalC"
        case .petalD: "petalD"
        case .sepalA: "sepalA"
        case .sepalB: "sepalB"
        case .stemleaf: "stemleaf"
        case .tbody: "tbody"
        case .calyx: "calyx"
        case .tl1: "tl1"
        case .tl2: "tl2"
        case .tl3: "tl3"
        case .tl4: "tl4"
        case .tbud: "tbud"
        case .tflower: "tflower"
        case .leafA: "leafA"
        case .leafB: "leafB"
        case .leafC: "leafC"
        case .sprout: "sprout"
        }
    }
}

struct PlantPart: Sendable {
    /// Drawn length from base to tip, in part units.
    let length: Double
    let minX: Double
    let minY: Double
    let maxX: Double
    let maxY: Double
    /// The wider side's half-width: `max(-minX, maxX)`.
    let half: Double
    let layers: [PartLayer]

    fileprivate init(name: String, raw: RawPart) throws {
        guard raw.box.count == 4 else { throw PlantPartsError.malformed(name, "box needs four numbers") }
        length = raw.L
        minX = raw.box[0]
        minY = raw.box[1]
        maxX = raw.box[2]
        maxY = raw.box[3]
        half = max(-raw.box[0], raw.box[2])
        layers = try raw.layers.map { layer in
            for sub in layer.p where sub.count < 2 || (sub.count - 2) % 6 != 0 {
                throw PlantPartsError.malformed(name, "sub-path of \(sub.count) numbers is not a moveTo plus cubic segments")
            }
            return PartLayer(fill: layer.f, isInk: (layer.ink ?? 0) != 0, subpaths: layer.p)
        }
    }
}

/// One filled layer: closed sub-paths, each a moveTo (x, y) then cubic segments (c1x, c1y, c2x, c2y, x, y), filled even-odd.
struct PartLayer: Sendable {
    let fill: String
    let isInk: Bool
    let subpaths: [[Double]]
}

enum PlantPartsError: Error, Equatable {
    case missingPart(String)
    case malformed(String, String)
}

private struct RawPart: Decodable {
    let L: Double
    let box: [Double]
    let layers: [RawLayer]
}

private struct RawLayer: Decodable {
    let f: String
    let ink: Int?
    let p: [[Double]]
}
