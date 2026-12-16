#if DEBUG
import Foundation

/// What `pillie://debug/garden` asks for, read from the link's query. Pure, so the Linux rule
/// tests build every debug state from the same parser the link uses.
enum GardenDebugLink: Equatable {
    case off
    /// The real garden, following the real log. `startOver` drops the saved garden first.
    case on(startOver: Bool)
    case sample(GardenDebugSample)

    init(_ url: URL) {
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let value = { (name: String) in query.last(where: { $0.name == name })?.value }
        switch value("switch") {
        case "off": self = .off
        case "on": self = .on(startOver: value("reset") == "1")
        default: self = .sample(GardenDebugSample(value))
        }
    }
}

/// A garden lived through the real rules from a log, opened once a day, then a few adjustments.
struct GardenDebugSample: Equatable {
    /// Oldest first. The last day is today.
    var log: [GardenDay.Kind]
    /// The run already going before the log's first day, as for a garden that starts on an
    /// update with a streak.
    var streak = 0
    /// Today's water is already on the plants. Every earlier day's was poured.
    var poured = false
    /// Cans bought on the first day after missed days that is not missed, as many as are on
    /// offer, with the seeds they cost added first.
    var cans = 0
    var seeds: Int?
    var shelves: Int?
    /// Every shelf open and every pot planted, at every stage in turn.
    var fillsEveryPot = false
    /// The first pots of the open shelves planted, at every stage in turn.
    var planted: Int?
    /// Days on track plant nothing.
    var isBare = false
    var watersItself = false
    var isHidden = false
    var hasPlus = true
    /// `menu=1` opens the seed menu over the garden, `carry=<kind>` opens it carrying that plant.
    var planting = GardenPlanting.idle
    /// Today is this day of a seven-day break. A sample does not follow the pill log, so without
    /// it today has a pill to take.
    var breakDay: Int?
    /// Today is this wearing day of a patch or ring.
    var wear: GardenHint.Wear?
    /// True owes "The garden dried out" again, false marks it seen, nil leaves it as it is.
    var owesDriedOutNote: Bool?

    var rest: GardenHint.Rest? {
        breakDay.map { .breakDay($0, of: 7) }
    }
    /// Step closer to a shelf as with Reduce Motion: a fade, and nothing travels.
    var calmMotion = false

    /// `log=TMR` spells the days out. Without it, `days` on track (9 by default), then `missed`
    /// missed, then `rest` rest days, at least one after missed days so today is not missed.
    init(_ value: (String) -> String?) {
        func number(_ name: String) -> Int? { value(name).flatMap(Int.init).map { max($0, 0) } }
        if let letters = value("log") {
            log = letters.compactMap(GardenDay.Kind.init(letter:))
        } else {
            let missed = number("missed") ?? 0
            log = Array(repeating: .onTrack, count: number("days") ?? 9)
                + Array(repeating: .missed, count: missed)
                + Array(repeating: .rest, count: max(number("rest") ?? 0, missed > 0 ? 1 : 0))
        }
        poured = value("water") == "poured"
        streak = number("streak") ?? 0
        isBare = value("bare") == "1"
        cans = number("cans") ?? 0
        seeds = number("seeds")
        shelves = number("shelves")
        fillsEveryPot = value("full") == "1"
        planted = number("planted")
        watersItself = value("itself") == "1"
        isHidden = value("hidden") == "1"
        hasPlus = value("plus") != "off"
        if let kind = value("carry").flatMap(PlantKind.init(rawValue:)) {
            planting = .carrying(kind)
        } else if value("menu") == "1" {
            planting = .choosing(for: nil)
        }
        breakDay = number("break").flatMap { (1...7).contains($0) ? $0 : nil }
        if let day = number("patch"), (1...7).contains(day) {
            wear = .patch(day: day, of: 7)
        } else if let day = number("ring"), (1...21).contains(day) {
            wear = .ring(day: day, of: 21)
        }
        owesDriedOutNote = value("note").map { $0 == "1" }
        calmMotion = value("rm") == "1"
    }

    /// An empty log is a first visit: a new garden settled today as a rest day.
    func garden(today: DayStamp) -> Garden {
        let days = Self.days(log.isEmpty ? [.rest] : log, carried: streak, today: today)
        var garden = Garden()
        var onTrackDays = 0
        var cansToBuy = cans
        for end in days.indices {
            garden.settle(Array(days[...end]), today: days[end].day)
            if cansToBuy > 0, days[end].kind != .missed, let offer = garden.canOffer {
                let count = min(cansToBuy, offer.missedDays)
                garden.debugSet(seeds: garden.seeds + count * Garden.canPrice)
                garden.buyCans(count)
                cansToBuy = 0
            }
            if days[end].kind == .onTrack, !isBare {
                let wanted: PlantKind = onTrackDays % 3 == 1 ? .tomato : .daisy
                if let pot = (0..<garden.potCount).first(where: { garden.plants[$0] == nil }), garden.plant(wanted, in: pot).isEmpty {
                    garden.plant(.daisy, in: pot)
                }
                onTrackDays += 1
            }
            if end < days.count - 1 || poured { garden.pourAll() }
        }
        if let shelves { garden.debugOpen(shelves: shelves) }
        // Only these two can be drawn yet.
        if fillsEveryPot { garden.debugFillEveryPot(with: [.daisy, .tomato], wateredOn: days[0].day.advanced(by: -1)) }
        if let planted { garden.debugFill(pots: planted, with: [.daisy, .tomato], wateredOn: days[0].day.advanced(by: -1)) }
        if let seeds { garden.debugSet(seeds: seeds) }
        if watersItself { garden.setWatersItself(true) }
        if isHidden { garden.setHidden(true, days: days, today: today) }
        if !hasPlus { garden.follow(days, today: today, hasPlus: false) }
        return garden
    }

    /// The run a pill taken today ends on. Today is never missed while it is open, so the pill
    /// stands in for whatever its letter says.
    var streakTakingToday: Int {
        Self.runs(log.dropLast() + [.onTrack], carried: streak).last ?? 1
    }

    private static func days(_ log: [GardenDay.Kind], carried: Int, today: DayStamp) -> [GardenDay] {
        zip(log.indices, zip(log, runs(log, carried: carried))).map { index, day in
            GardenDay(day: today.advanced(by: index + 1 - log.count), kind: day.0, streak: day.1)
        }
    }

    /// The run ending on each day, counted the way the app's streak is: a rest day neither adds
    /// to it nor ends it.
    private static func runs(_ log: some Sequence<GardenDay.Kind>, carried: Int) -> [Int] {
        var run = carried
        return log.map { kind in
            switch kind {
            case .onTrack: run += 1
            case .missed: run = 0
            case .rest: break
            }
            return run
        }
    }
}

private extension GardenDay.Kind {
    init?(letter: Character) {
        switch letter {
        case "T": self = .onTrack
        case "M": self = .missed
        case "R": self = .rest
        default: return nil
        }
    }
}
#endif
