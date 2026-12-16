import Foundation

/// The garden and its rules. Days come in from the streak, so nothing here reads a clock.
///
/// The garden keeps a ledger of what it applied for every day it has seen. Settling compares the
/// log with the ledger and applies only the differences, so a day pays once, an undo or a fix in
/// History takes back exactly what the day gave, and the same log always settles the same way.
///
/// Saved as JSON. A field added later must decode when it is absent, or the saved garden is lost.
struct Garden: Codable, Equatable {
    static let potsPerShelf = 5
    static let starterSeeds = 5
    static let canPrice = 10
    /// Missed days in a row that kill the wall.
    static let fatalRun = 4

    private static let daySeeds = 1
    private static let seventhDaySeeds = 4

    /// Signed, so a seed taken back after it was spent is owed, and undo then redo mints nothing.
    private var balance = Garden.starterSeeds
    private(set) var plants: [Int: GardenPlant] = [:]
    /// The on-track day that filled the can. Nil is an empty can.
    private(set) var can: DayStamp?
    /// The day last settled as today.
    private(set) var today: DayStamp?
    private var ledger: [DayStamp: Applied] = [:]
    /// Missed days a bought can covered.
    private(set) var coveredDays: Set<DayStamp> = []
    private(set) var bestStreak = 0
    /// Shelves opened with seeds ahead of their streak, counted from shelf two.
    private(set) var shelvesBought = 0
    /// The top shelf the streak opened, until the wall has been seen with it. Bought shelves are
    /// never marked.
    private(set) var newShelf: Int?
    /// The garden began with a streak that opened shelves, and the wall has not been seen yet.
    /// Optional so a garden saved without it still decodes.
    private var beganAhead: Bool?
    private(set) var watersItself = false
    private(set) var isHidden = false
    /// The seeds held when the garden was hidden, so showing it again can say what was saved.
    /// Nil while it shows. Optional so a garden saved without it still decodes.
    private(set) var seedsWhenHidden: Int?
    /// No Pillie Plus.
    private(set) var isLocked = false

    private struct Applied: Codable, Equatable {
        let kind: GardenDay.Kind
        let seeds: Int
        /// Settled while frozen: it paid its seeds and did nothing to the plants.
        let frozen: Bool

        var effect: Effect {
            switch (kind, frozen) {
            case (.onTrack, false): .fill
            case (.missed, false): .dry
            default: .nothing
            }
        }
    }

    private enum Effect {
        case fill, dry, nothing
    }

    var seeds: Int { max(0, balance) }
    var isFrozen: Bool { isHidden || isLocked }
    var firstDay: DayStamp? { ledger.keys.min() }

    var shelves: Int {
        1 + max(GardenShelf.unlocks.filter { $0.streak <= bestStreak }.count, shelvesBought)
    }

    var potCount: Int { shelves * Self.potsPerShelf }

    /// The days in a row behind the shelves a new garden opened with. Nil once the wall has been seen.
    var headStart: Int? { beganAhead == true ? bestStreak : nil }

    /// What opens the next shelf. Nil once every shelf is open.
    var nextShelf: GardenShelf.Unlock? {
        GardenShelf.unlocks.indices.contains(shelves - 1) ? GardenShelf.unlocks[shelves - 1] : nil
    }

    /// `streak` is the one on Home. Nil once every shelf is open, or while the garden is frozen.
    func shelfOffer(streak: Int) -> ShelfOffer? {
        guard !isFrozen, let unlock = nextShelf else { return nil }
        return ShelfOffer(shelf: shelves + 1, unlock: unlock, daysLeft: max(1, unlock.streak - streak), seeds: seeds)
    }

    var water: GardenWaterLevel {
        guard can != nil else { return .empty }
        if plants.isEmpty { return .full }
        return plants.keys.contains(where: canWater) ? .full : .poured
    }

    /// Missed days behind today since the last day on track that no can has covered. Breaks and
    /// frozen days pause it.
    var missedDays: Int {
        guard let today else { return 0 }
        return currentRun(before: today).count { !$0.frozen && !coveredDays.contains($0.day) }
    }

    /// Nil when there is nothing to buy: no missed day behind today, every one covered, or the
    /// wall already dead, which a can never undoes. A missed day lived frozen dried nothing, so
    /// no can covers it.
    var canOffer: CanOffer? {
        guard !isFrozen, let today else { return nil }
        let open = currentRun(before: today).filter { !$0.frozen && !coveredDays.contains($0.day) }.map(\.day).sorted()
        guard !open.isEmpty, open.count < Self.fatalRun else { return nil }
        return CanOffer(days: open)
    }

    /// Cans covered every missed day behind today, and none was lived frozen, which no can covers.
    var isRunCovered: Bool {
        guard !isFrozen, let today else { return false }
        let run = currentRun(before: today)
        return !run.isEmpty && run.allSatisfy { !$0.frozen && coveredDays.contains($0.day) }
    }

    func canAfford(_ kind: PlantKind) -> Bool { seeds >= kind.row.price }

    func canPlant(_ kind: PlantKind, in pot: Int) -> Bool {
        today != nil && !isFrozen && (0..<potCount).contains(pot) && plants[pot] == nil && canAfford(kind)
    }

    var hasEmptyPot: Bool { (0..<potCount).contains { plants[$0] == nil } }

    /// A plant still alive that was planted before `day`. The review ask's first seed moment.
    func hasLivingPlant(plantedBefore day: DayStamp) -> Bool {
        plants.values.contains { !$0.isDead && $0.plantedOn < day }
    }

    /// Where a living plant stands with the water in the can. Nil with an empty can, an empty pot
    /// or a dead plant: there is nothing to pour and nothing to say.
    func thirst(of pot: Int) -> GardenThirst? {
        guard !isFrozen, let can, let plant = plants[pot], !plant.isDead else { return nil }
        return plant.watered?.day == can ? .watered : .waiting
    }

    func canWater(_ pot: Int) -> Bool { thirst(of: pot) == .waiting }

    var potsToWater: [Int] { plants.keys.filter(canWater).sorted() }

    /// Some plant already drank the water in the can.
    var hasPouredToday: Bool {
        guard let can else { return false }
        return plants.values.contains { $0.watered?.day == can }
    }

    // MARK: - Settling

    /// Works the log out against what the garden already applied. `days` is oldest first, ends on
    /// `today`, and may reach back over settled days when the log was corrected. Days it leaves
    /// out are left alone.
    @discardableResult
    mutating func settle(_ days: [GardenDay], today: DayStamp) -> [GardenChange] {
        // Days before the newest one settled are history, even when the clock has gone back.
        let newest = ledger.keys.max()
        let fatalBefore = fatalDays
        let shelvesBefore = shelves
        let days = days.filter { $0.day <= today }
        var changes: [GardenChange] = []
        var killedLive: Set<DayStamp> = []
        for day in days {
            let target = record(for: day, today: today)
            let old = ledger[day.day]
            guard target != old else { continue }
            let isLive = newest.map { day.day >= $0 } ?? true
            changes += paySeeds(from: old?.seeds ?? 0, to: target.seeds, on: day.day, today: today, isLive: isLive)
            let oldEffect = old?.effect ?? .nothing
            ledger[day.day] = target
            guard oldEffect != target.effect else { continue }
            changes += leave(oldEffect, on: day.day)
            changes += enter(target.effect, on: day.day, isLive: isLive)
            if isLive, target.effect == .dry, fatalDays.contains(day.day) {
                changes += killWall(on: day.day)
                killedLive.insert(day.day)
            }
        }
        changes += soak(before: today)
        changes += recountDeaths(fatalBefore: fatalBefore, killedLive: killedLive)
        bestStreak = max(bestStreak, days.map(\.streak).max() ?? 0)
        if shelves > shelvesBefore {
            changes += (shelvesBefore + 1...shelves).map { .shelfOpened(shelf: $0, by: .streak) }
            // On the very first settle every shelf is new, so none is marked: the hint row says
            // what the streak opened instead.
            if self.today != nil { newShelf = shelves } else { beganAhead = true }
        }
        if watersItself {
            changes += water(plants.keys.sorted(), from: .itself)
        }
        self.today = today
        return changes
    }

    /// What the ledger should hold for `day`. Today is never missed while it is still open. A day
    /// keeps the frozen flag it was first settled with, so freezing never takes back what today
    /// already gave, except that today wakes with the garden.
    private func record(for day: GardenDay, today: DayStamp) -> Applied {
        let kind: GardenDay.Kind = day.day == today && day.kind != .onTrack ? .rest : day.kind
        let seeds = switch kind {
        case .onTrack: day.streak > 0 && day.streak.isMultiple(of: 7) ? Self.seventhDaySeeds : Self.daySeeds
        case .missed, .rest: 0
        }
        let frozen = day.day == today && !isFrozen ? false : ledger[day.day]?.frozen ?? isFrozen
        return Applied(kind: kind, seeds: seeds, frozen: frozen)
    }

    private mutating func paySeeds(from old: Int, to new: Int, on day: DayStamp, today: DayStamp, isLive: Bool) -> [GardenChange] {
        balance += new - old
        if new > old {
            let reason: GardenChange.SeedReason = !isLive ? .corrected : new == Self.seventhDaySeeds ? .seventhDay : .day
            return [.seedsPaid(new - old, reason: reason)]
        }
        if new < old {
            return [.seedsTakenBack(old - new, reason: day == today ? .undone : .corrected)]
        }
        return []
    }

    private mutating func leave(_ effect: Effect, on day: DayStamp) -> [GardenChange] {
        switch effect {
        case .fill:
            return takeWaterBack(from: day)
        case .dry:
            // A bought can already lifted the plants for this day, and its seeds stay spent.
            if coveredDays.remove(day) != nil { return [] }
            let lifted = step(plantsBy: day) { $0.recover() }
            return lifted > 0 ? [.recovered(plants: lifted, by: .corrected)] : []
        case .nothing:
            return []
        }
    }

    /// A day long over only pays its seed when corrected to on track: its water is gone.
    private mutating func enter(_ effect: Effect, on day: DayStamp, isLive: Bool) -> [GardenChange] {
        switch (effect, isLive) {
        case (.fill, true):
            let soaked = soak(before: day)
            can = day
            return soaked + [.canFilled]
        case (.dry, true):
            let soaked = soak(before: day)
            can = nil
            let dried = step(plantsBy: day) { $0.dry() }
            return soaked + (dried > 0 ? [.dried(plants: dried, by: .missedDay)] : [])
        case (.dry, false):
            let dried = step(plantsBy: day) { $0.dry() }
            return dried > 0 ? [.dried(plants: dried, by: .corrected)] : []
        case (.fill, false), (.nothing, _):
            return []
        }
    }

    private mutating func takeWaterBack(from day: DayStamp) -> [GardenChange] {
        if can == day { can = nil }
        var pots: [Int] = []
        var drier = 0
        for pot in plants.keys.sorted() {
            guard let plant = plants[pot], !plant.isDead, plant.watered?.day == day else { continue }
            pots.append(pot)
            if plants[pot]?.takeWaterBack() == .recovered { drier += 1 }
        }
        return (pots.isEmpty ? [] : [.waterTakenBack(pots: pots)]) + (drier > 0 ? [.dried(plants: drier, by: .undone)] : [])
    }

    /// Water nobody poured reaches every plant overnight, so pouring is never a chore owed.
    private mutating func soak(before day: DayStamp) -> [GardenChange] {
        guard !isFrozen, let filled = can, filled < day else { return [] }
        let changes = water(plants.keys.sorted(), from: .soakedIn)
        can = nil
        return changes
    }

    private mutating func killWall(on day: DayStamp) -> [GardenChange] {
        let died = step(plantsBy: day) { plant in
            plant.die()
            return true
        }
        return died > 0 ? [.wallDied(plants: died)] : []
    }

    /// Kills for runs a corrected log made fatal, then brings back plants no fatal day reaches now.
    private mutating func recountDeaths(fatalBefore: Set<DayStamp>, killedLive: Set<DayStamp>) -> [GardenChange] {
        let fatal = fatalDays
        var changes: [GardenChange] = []
        for day in fatal.subtracting(fatalBefore).subtracting(killedLive).sorted() {
            changes += killWall(on: day)
        }
        var revived = 0
        for (pot, plant) in plants where plant.isDead && !fatal.contains(where: { $0 >= plant.plantedOn }) {
            plants[pot]?.revive()
            revived += 1
        }
        return changes + (revived > 0 ? [.revived(plants: revived)] : [])
    }

    /// Missed days that are the fourth or later in a row. A day on track ends the run, and a
    /// break, a frozen day or a covered day neither adds to it nor ends it.
    private var fatalDays: Set<DayStamp> {
        var run = 0
        var fatal: Set<DayStamp> = []
        for (day, applied) in ledger.sorted(by: { $0.key < $1.key }) {
            switch applied.kind {
            case .onTrack:
                run = 0
            case .missed where !applied.frozen && !coveredDays.contains(day):
                run += 1
                if run >= Self.fatalRun { fatal.insert(day) }
            case .missed, .rest:
                break
            }
        }
        return fatal
    }

    /// The missed days behind today since the last day on track, newest first, with whether each
    /// was lived frozen. Breaks pause it, so it survives the first day back.
    private func currentRun(before today: DayStamp) -> [(day: DayStamp, frozen: Bool)] {
        var run: [(day: DayStamp, frozen: Bool)] = []
        for (day, applied) in ledger.sorted(by: { $0.key > $1.key }) where day < today {
            if applied.kind == .onTrack { break }
            if applied.kind == .missed { run.append((day, applied.frozen)) }
        }
        return run
    }

    // MARK: - Actions

    /// Needs a settled garden: the plant is dated today.
    @discardableResult
    mutating func plant(_ kind: PlantKind, in pot: Int) -> [GardenChange] {
        guard let today, canPlant(kind, in: pot) else { return [] }
        balance -= kind.row.price
        plants[pot] = GardenPlant(kind: kind, plantedOn: today)
        return [.planted(pot: pot, kind: kind, price: kind.row.price)]
    }

    @discardableResult
    mutating func pour(_ pot: Int) -> [GardenChange] {
        water([pot], from: .poured)
    }

    @discardableResult
    mutating func pourAll() -> [GardenChange] {
        water(plants.keys.sorted(), from: .poured)
    }

    /// Clears a pot, living or dead. Its seeds do not come back.
    @discardableResult
    mutating func remove(_ pot: Int) -> [GardenChange] {
        guard !isFrozen, let plant = plants.removeValue(forKey: pot) else { return [] }
        return [.removed(pot: pot, kind: plant.kind, wasDead: plant.isDead)]
    }

    /// Covers the oldest missed day on offer and lifts every dry plant a step. Nothing grows.
    @discardableResult
    mutating func buyCan() -> [GardenChange] {
        guard let offer = canOffer, seeds >= Self.canPrice else { return [] }
        balance -= Self.canPrice
        coveredDays.insert(offer.day)
        let lifted = step(plantsBy: nil) { $0.recover() }
        return [.canBought(covering: offer.day)]
            + (lifted > 0 ? [.recovered(plants: lifted, by: .boughtCan)] : [])
    }

    /// Buys `count` cans at once, or none when the open days or the seeds fall short.
    @discardableResult
    mutating func buyCans(_ count: Int) -> [GardenChange] {
        guard let offer = canOffer, (1...offer.missedDays).contains(count), seeds >= count * Self.canPrice else { return [] }
        var changes: [GardenChange] = []
        for _ in 0..<count { changes += buyCan() }
        return changes
    }

    @discardableResult
    mutating func buyNextShelf() -> [GardenChange] {
        guard !isFrozen, let price = nextShelf?.seeds, seeds >= price else { return [] }
        balance -= price
        shelvesBought = shelves
        return [.shelfOpened(shelf: shelves, by: .seeds(price))]
    }

    mutating func shelfSeen() {
        newShelf = nil
        beganAhead = nil
    }

    /// Turning it on with water in the can pours it.
    @discardableResult
    mutating func setWatersItself(_ on: Bool) -> [GardenChange] {
        watersItself = on
        return on ? water(plants.keys.sorted(), from: .itself) : []
    }

    /// Days lived hidden pay their seeds and do nothing to the plants, like days without Plus.
    @discardableResult
    mutating func setHidden(_ on: Bool, days: [GardenDay], today: DayStamp) -> [GardenChange] {
        let wasHidden = isHidden
        let changes = set(\.isHidden, on, days: days, today: today)
        if !on {
            seedsWhenHidden = nil
        } else if !wasHidden {
            seedsWhenHidden = seeds
        }
        return changes
    }

    /// The store's way in. `hasPlus` false freezes the garden before the days are settled; when it
    /// comes back the days are first settled frozen, then the garden wakes and today is settled again.
    @discardableResult
    mutating func follow(_ days: [GardenDay], today: DayStamp, hasPlus: Bool) -> [GardenChange] {
        set(\.isLocked, !hasPlus, days: days, today: today)
    }

    /// A freeze takes effect before the days are settled, so a gap lived frozen is never missed.
    /// A wake takes effect after they are settled frozen, so only today is settled awake.
    private mutating func set(_ flag: WritableKeyPath<Garden, Bool>, _ on: Bool, days: [GardenDay], today: DayStamp) -> [GardenChange] {
        let wakes = self[keyPath: flag] && !on
        guard wakes else {
            self[keyPath: flag] = on
            return settle(days, today: today)
        }
        let frozen = settle(days, today: today)
        self[keyPath: flag] = false
        return frozen + settle(days, today: today)
    }

    // MARK: - Plants

    private mutating func water(_ pots: [Int], from source: GardenChange.WaterSource) -> [GardenChange] {
        guard let can else { return [] }
        let pots = pots.filter { canWater($0) }
        guard !pots.isEmpty else { return [] }
        var grew: [GardenChange] = []
        var recovered = 0
        for pot in pots {
            guard var plant = plants[pot] else { continue }
            switch plant.water(on: can) {
            case .grew: grew.append(.grew(pot: pot, kind: plant.kind, to: plant.stage))
            case .recovered: recovered += 1
            case .none: break
            }
            plants[pot] = plant
        }
        return [.watered(pots: pots, by: source)] + grew
            + (recovered > 0 ? [.recovered(plants: recovered, by: source.recoverReason)] : [])
    }

    /// Runs `change` on every living plant above the soil that was planted by `day` (every one
    /// when nil), and counts the plants it changed.
    private mutating func step(plantsBy day: DayStamp?, _ change: (inout GardenPlant) -> Bool) -> Int {
        var changed = 0
        for pot in plants.keys {
            guard var plant = plants[pot], !plant.isDead, !plant.isUnderground else { continue }
            if let day, plant.plantedOn > day { continue }
            if change(&plant) {
                plants[pot] = plant
                changed += 1
            }
        }
        return changed
    }
}

extension Garden {
    /// A garden that is only looked at, as the onboarding sample is. It never settles a day, so
    /// nothing in it grows or dries, and nobody saves it.
    init(showing shelves: Int, plants: [Int: GardenPlant]) {
        self.init()
        shelvesBought = min(max(shelves, 1), GardenShelf.unlocks.count + 1) - 1
        let pots = potCount
        self.plants = plants.filter { $0.key < pots }
    }
}

private extension GardenChange.WaterSource {
    var recoverReason: GardenChange.RecoverReason {
        switch self {
        case .poured: .poured
        case .soakedIn: .soakedIn
        case .itself: .itself
        }
    }
}

#if DEBUG
extension Garden {
    /// Debug links set what the rules only reach over months.
    mutating func debugSet(seeds: Int) {
        balance = seeds
    }

    /// Like the fills below, it clears the new-shelf mark, so a set-up wall shows no chip.
    mutating func debugOpen(shelves: Int) {
        shelvesBought = max(shelvesBought, min(shelves, GardenShelf.unlocks.count + 1) - 1)
        newShelf = nil
    }

    /// Opens every shelf and fills every pot, alternating `kinds`, at every stage in turn.
    mutating func debugFillEveryPot(with kinds: [PlantKind], wateredOn day: DayStamp) {
        shelvesBought = GardenShelf.unlocks.count
        plants = [:]
        newShelf = nil
        debugFill(pots: potCount, with: kinds, wateredOn: day)
    }

    /// Plants the first `count` pots of the open shelves, alternating `kinds`, at every stage in turn.
    mutating func debugFill(pots count: Int, with kinds: [PlantKind], wateredOn day: DayStamp) {
        newShelf = nil
        for pot in 0..<min(count, potCount) {
            var plant = GardenPlant(kind: kinds[pot % kinds.count], plantedOn: day)
            for _ in 0..<pot % GardenPlant.Stage.allCases.count { _ = plant.water(on: day) }
            plants[pot] = plant
        }
    }
}
#endif
