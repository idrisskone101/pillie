import Foundation

/// The vector parts plants are drawn from, read from `GardenParts.bin` (written by `scripts/garden-rig/pack-parts.py`).
///
/// Opening the file reads only its index: each part's name and measurements. A part's outlines are
/// decoded the first time something draws it, so a garden pays for the plants on its shelves and not for all 588 parts.
final class PlantParts: @unchecked Sendable {
    private let data: Data
    private let table: [PlantPart]
    private let offsets: [Int]
    private let ids: [String: Int]
    private let lock = NSLock()
    private var decoded: [Int: [PartLayer]] = [:]

    init(data: Data) throws {
        var reader = Reader(data: data)
        guard try reader.bytes(4) == Array("PGP1".utf8) else { throw PlantPartsError.malformed("header", "not a garden parts file") }
        let count = Int(try reader.uint32())
        var table: [PlantPart] = [], offsets: [Int] = [], ids: [String: Int] = [:]
        table.reserveCapacity(count)
        for id in 0..<count {
            let nameLength = Int(try reader.uint8())
            let name = String(decoding: try reader.bytes(nameLength), as: UTF8.self)
            let length = try reader.tenths()
            let minX = try reader.tenths(), minY = try reader.tenths(), maxX = try reader.tenths(), maxY = try reader.tenths()
            let offset = Int(try reader.uint32())
            guard offset < data.count else { throw PlantPartsError.malformed(name, "layers start past the end of the file") }
            table.append(PlantPart(id: id, name: name, length: length, minX: minX, minY: minY, maxX: maxX, maxY: maxY))
            offsets.append(offset)
            ids[name] = id
        }
        self.data = data
        self.table = table
        self.offsets = offsets
        self.ids = ids
    }

    /// Maps the file instead of reading it, so only the parts that get drawn are paged in.
    convenience init(contentsOf url: URL) throws {
        try self.init(data: Data(contentsOf: url, options: .alwaysMapped))
    }

    /// The parts file that ships in the app, opened once.
    static func bundled() throws -> PlantParts { try shipped.get() }

    private static let shipped = Result {
        guard let url = Bundle.main.url(forResource: "GardenParts", withExtension: "bin") else {
            throw PlantPartsError.malformed("GardenParts.bin", "not in the app bundle")
        }
        return try PlantParts(contentsOf: url)
    }

    var names: [String] { table.map(\.name) }

    func part(named name: String) throws -> PlantPart {
        guard let id = ids[name] else { throw PlantPartsError.missingPart(name) }
        return table[id]
    }

    /// The part's filled layers, back to front.
    func layers(of part: PlantPart) -> [PartLayer] {
        lock.lock()
        defer { lock.unlock() }
        if let hit = decoded[part.id] { return hit }
        do {
            let layers = try decodeLayers(at: offsets[part.id])
            decoded[part.id] = layers
            return layers
        } catch {
            // The part draws as nothing, and says so once.
            decoded[part.id] = []
            FileHandle.standardError.write(Data("garden parts: \(part.name) did not decode: \(error)\n".utf8))
            return []
        }
    }

    private func decodeLayers(at offset: Int) throws -> [PartLayer] {
        var reader = Reader(data: data, at: offset)
        let count = Int(try reader.uint8())
        var layers: [PartLayer] = []
        layers.reserveCapacity(count)
        for _ in 0..<count {
            let rgb = try reader.bytes(3)
            let isInk = try reader.uint8() != 0
            let subCount = Int(try reader.uint16())
            var subpaths: [[Double]] = []
            subpaths.reserveCapacity(subCount)
            for _ in 0..<subCount {
                let numbers = Int(try reader.uint16())
                guard numbers >= 2, (numbers - 2) % 6 == 0 else {
                    throw PlantPartsError.malformed("layer", "sub-path of \(numbers) numbers is not a moveTo plus cubic segments")
                }
                var sub = [Double](repeating: 0, count: numbers)
                for k in 0..<numbers { sub[k] = try reader.tenths() }
                subpaths.append(sub)
            }
            let fill = "#" + rgb.map { String($0 >> 4, radix: 16) + String($0 & 15, radix: 16) }.joined()
            layers.append(PartLayer(fill: fill, isInk: isInk, subpaths: subpaths))
        }
        return layers
    }
}

/// One part's measurements, in part units. Its outlines come from `PlantParts.layers(of:)`.
struct PlantPart: Hashable, Sendable {
    let id: Int
    let name: String
    /// Drawn length from base to tip.
    let length: Double
    let minX: Double
    let minY: Double
    let maxX: Double
    let maxY: Double

    /// The wider side's half-width.
    var half: Double { max(-minX, maxX) }
    var midX: Double { (minX + maxX) / 2 }

    static func == (a: PlantPart, b: PlantPart) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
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

private struct Reader {
    let data: Data
    var at: Int

    init(data: Data, at: Int = 0) {
        self.data = data
        self.at = at
    }

    mutating func bytes(_ count: Int) throws -> [UInt8] {
        guard count >= 0, at + count <= data.count else { throw PlantPartsError.malformed("file", "ends early at byte \(at)") }
        defer { at += count }
        let start = data.startIndex + at
        return Array(data[start..<start + count])
    }

    mutating func uint8() throws -> UInt8 { try bytes(1)[0] }

    mutating func uint16() throws -> UInt16 {
        let b = try bytes(2)
        return UInt16(b[0]) | UInt16(b[1]) << 8
    }

    mutating func uint32() throws -> UInt32 {
        let b = try bytes(4)
        return UInt32(b[0]) | UInt32(b[1]) << 8 | UInt32(b[2]) << 16 | UInt32(b[3]) << 24
    }

    /// A coordinate stored as tenths in a signed 16-bit integer.
    mutating func tenths() throws -> Double {
        Double(Int16(bitPattern: try uint16())) / 10
    }
}
