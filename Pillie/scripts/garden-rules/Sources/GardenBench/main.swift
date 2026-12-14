import Foundation

// Times one settle over a whole log, the way GardenStore settles on every open, log and fix.
// Run with `swift run -c release --package-path scripts/garden-rules GardenBench`.

/// Packs of 21 days on track and a 7-day break, with a missed day every 45 days.
func pattern(days: Int) -> [GardenDay.Kind] {
    (0..<days).map { index in
        if index % 45 == 44 { return .missed }
        return index % 28 < 21 ? .onTrack : .rest
    }
}

func log(_ kinds: [GardenDay.Kind], today: DayStamp) -> [GardenDay] {
    var run = 0
    return kinds.enumerated().map { index, kind in
        switch kind {
        case .onTrack: run += 1
        case .missed: run = 0
        case .rest: break
        }
        return GardenDay(day: today.advanced(by: index + 1 - kinds.count), kind: kind, streak: run)
    }
}

func median(_ runs: Int, _ body: () -> Void) -> Double {
    let clock = ContinuousClock()
    let times = (0..<runs).map { _ in clock.measure(body) / .milliseconds(1) }.sorted()
    return times[times.count / 2]
}

let today = DayStamp(Date())
print("years  days  no change ms  fix a middle day ms  save ms  saved KB")
for years in [1, 3, 10] {
    let kinds = pattern(days: years * 365)
    let days = log(kinds, today: today)
    var base = Garden()
    base.settle(days, today: today)
    while !base.buyNextShelf().isEmpty {}
    for pot in 0..<base.potCount { base.plant(.daisy, in: pot) }

    var fixedKinds = kinds
    let middle = kinds.count / 2
    fixedKinds[middle] = kinds[middle] == .onTrack ? .missed : .onTrack
    let fixed = log(fixedKinds, today: today)

    let unchanged = median(21) {
        var garden = base
        precondition(garden.settle(days, today: today).isEmpty)
    }
    let corrected = median(21) {
        var garden = base
        precondition(!garden.settle(fixed, today: today).isEmpty)
    }
    var size = 0
    let save = median(21) { size = (try? JSONEncoder().encode(base))?.count ?? 0 }
    let row = [
        String(years).padding(toLength: 7, withPad: " ", startingAt: 0),
        String(days.count).padding(toLength: 6, withPad: " ", startingAt: 0),
        String(format: "%.2f", unchanged).padding(toLength: 14, withPad: " ", startingAt: 0),
        String(format: "%.2f", corrected).padding(toLength: 21, withPad: " ", startingAt: 0),
        String(format: "%.2f", save).padding(toLength: 9, withPad: " ", startingAt: 0),
        String(size / 1024),
    ]
    print(row.joined())
}
