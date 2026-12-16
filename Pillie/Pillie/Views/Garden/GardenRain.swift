import Foundation

/// Water all: rain passes down the open shelves one at a time, the top shelf first. Shelves are
/// counted from the lowest, as the pots are, so the rain runs from `shelves - 1` down to 0.
struct GardenRain: Equatable {
    /// The board's "about two seconds for the whole wall".
    static let wall: TimeInterval = 2.0
    /// A wall of one or two shelves still rains this long on each.
    static let longestTurn: TimeInterval = 0.6

    let shelves: Int
    private(set) var elapsed: TimeInterval = 0

    init(shelves: Int) {
        self.shelves = shelves
    }

    var turn: TimeInterval { min(Self.longestTurn, Self.wall / Double(max(1, shelves))) }
    var duration: TimeInterval { turn * Double(shelves) }

    /// The shelf under the rain. Nil once it is over.
    var shelf: Int? { shelf(at: elapsed) }

    func shelf(at time: TimeInterval) -> Int? {
        guard time >= 0, time < duration else { return nil }
        return shelves - 1 - Int(time / turn)
    }

    /// The shelves still to rain on, the one under the rain first.
    var remaining: [Int] {
        guard let shelf else { return [] }
        return Array((0...shelf).reversed())
    }

    /// Moves the rain on and answers the shelves whose turn ended, in the order they ended.
    mutating func advance(by dt: TimeInterval) -> [Int] {
        let before = remaining
        elapsed += dt
        return Array(before.dropLast(remaining.count))
    }
}
