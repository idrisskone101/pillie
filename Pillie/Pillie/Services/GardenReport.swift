import Foundation

/// One garden event for product analytics (ENG-301). Steps and counts only: never a date, a day,
/// the method or the pack. `GardenEvent+Analytics.swift` spells the names PostHog sees.
enum GardenEvent: Equatable {
    case opened(source: OpenSource, wall: Wall)
    case homeCardViewed(Wall)
    case homeCardTapped(HomeCardAction)
    case seedsChanged(amount: Int, reason: SeedReason, seeds: Int)
    /// Once for each day's can.
    case watered(method: WaterMethod, plantsWatered: Int, plantsGrew: Int)
    case seedMenuOpened(seeds: Int, potsEmpty: Int, blocked: SeedMenuBlock)
    /// `shelf` counts from 1.
    case plantPlanted(PlantKind, price: Int, shelf: Int, seeds: Int, first: Bool)
    /// `days` from planting to the day of the can that grew it, nil when no one can was that day's.
    case plantGrown(PlantKind, days: Int?)
    case plantCut(CutAction, PlantKind, stage: GardenPlant.Stage)
    case shelfZoomed(shelf: Int)
    case shelfOfferViewed(shelf: Int, price: Int, seeds: Int, daysLeft: Int)
    case shelfUnlocked(shelf: Int, by: ShelfMethod)
    case conditionChanged(from: WallCondition, to: WallCondition, reason: ConditionReason, plantsAlive: Int)
    case wallDied(plantsLost: Int, shelvesOpen: Int, seeds: Int)
    case canOfferViewed(CanSurface, missedDays: MissedDays, seeds: Int, canAfford: Bool)
    /// One purchase, however many cans it holds. Cans are only sold in the Garden tab.
    /// `missedDays` is the offer's, nil when no can was on offer before buying.
    case canBought(cans: Int, missedDays: MissedDays?, keptStreak: Bool, seeds: Int)
    case lockedViewed(plantsAlive: Int, seeds: Int, hadPlus: Bool)
    /// `settings_change_saved`, the event every other setting already sends.
    case settingSaved(GardenSetting, enabled: Bool)

    enum OpenSource: String, Equatable {
        case tab
        case homeCard = "home_card"
        case seedRow = "seed_row"
        case whatsNew = "whats_new"

        /// Rides `pillieOpenTab` when something other than the tab bar opens the garden.
        static let userInfoKey = "gardenOpenSource"
    }

    enum HomeCardAction: String, Equatable {
        case open, pour
    }

    enum SeedReason: String, Equatable {
        /// The seeds every new garden starts with.
        case start
        case day
        case seventhDay = "seventh_day"
        case undone
        case corrected
    }

    /// Ordered: a can poured in more than one way reports the most deliberate.
    enum WaterMethod: String, Codable, Comparable {
        case soakedIn = "soaked_in"
        case auto
        case pour
        case waterAll = "water_all"

        private var rank: Int {
            switch self {
            case .soakedIn: 0
            case .auto: 1
            case .pour: 2
            case .waterAll: 3
            }
        }

        static func < (lhs: WaterMethod, rhs: WaterMethod) -> Bool { lhs.rank < rhs.rank }
    }

    enum SeedMenuBlock: String, Equatable {
        case none
        case noEmptyPot = "no_empty_pot"
        case notEnoughSeeds = "not_enough_seeds"
    }

    enum CutAction: String, Equatable {
        case trim
        case clearDead = "clear_dead"
        case remove
    }

    enum ShelfMethod: Equatable {
        case streak
        case seeds(price: Int)
    }

    enum ConditionReason: String, Equatable {
        case missedDay = "missed_day"
        case watered
        case can
        case corrected
    }

    enum CanSurface: String, Codable, Equatable {
        case garden, home
        case seedRow = "seed_row"
    }

    /// 1, 2 or 3, where 3 means three or more.
    struct MissedDays: Equatable {
        let value: Int

        init(_ days: Int) {
            value = min(max(days, 1), 3)
        }
    }

    /// The wall as `garden_opened` and the Home card see it.
    struct Wall: Equatable {
        let plantsAlive: Int
        let plantsDead: Int
        let potsEmpty: Int
        let shelvesOpen: Int
        let seeds: Int
        let condition: WallCondition
        let can: CanLevel
    }

    enum CanLevel: String, Equatable {
        case full, part, empty

        init(_ garden: Garden) {
            switch garden.water {
            case .full: self = garden.hasPouredToday ? .part : .full
            case .empty, .poured: self = .empty
            }
        }
    }
}

/// The wall's state in one word: its driest living plant above the soil, dead once the wall has
/// died and nothing living stands, and resting while nothing above the soil can dry.
enum WallCondition: String, Codable, Equatable {
    case fresh, thirsty, wilting, dried, dead, resting

    /// Nil for resting, which is no step on the way from fresh to dead.
    fileprivate var step: Int? {
        switch self {
        case .fresh: 0
        case .thirsty: 1
        case .wilting: 2
        case .dried: 3
        case .dead: 4
        case .resting: nil
        }
    }
}

enum GardenSetting: Equatable {
    case watersItself, hidden
}

/// How a hand on the screen watered: the can dragged over a pot, or Water all's rain.
enum GardenPour: Equatable {
    case can, rain
}

/// What came on screen, for the events only a view can see.
enum GardenSighting: Equatable {
    /// The Garden tab became visible.
    case tab(GardenEvent.OpenSource)
    case homeCard
    case homeCardTapped(GardenEvent.HomeCardAction)
    /// The seed row on the pill taken screen offered a can.
    case seedRowCanOffer
    case seedMenu
    /// Counted from 1.
    case shelfZoomed(shelf: Int)
    case shelfOffer(ShelfOffer)
}

/// Why `GardenStore` worked the garden: anything that goes through its one funnel.
enum GardenMoment: Equatable {
    /// The log settled, or a plant, a can or a shelf was bought, or the new shelf was seen.
    case changed
    case poured(GardenPour)
    /// The shears at the soil.
    case removed
    /// The dried out note's button.
    case clearedDead
    case set(GardenSetting, on: Bool)
    /// The shears cut a leaf or a stem. It changes no rule.
    case trimmed(pot: Int)
    /// The app went to the background.
    case left
    case saw(GardenSighting)
}

/// The garden's person properties, sent with `$set`.
struct GardenPersonState: Codable, Equatable {
    enum State: String, Codable {
        case none, planted, grown, dead, hidden, locked
    }

    let state: State
    /// Nil while hidden: a hidden garden says only that it is hidden.
    let plantsAlive: Int?
    let shelvesOpen: Int?
}

/// What the report sends for one moment. `person` rides the first event.
struct GardenBatch: Equatable {
    var events: [GardenEvent] = []
    var person: GardenPersonState?
}

/// The garden's memory of what it reported, and the pure translation from what the garden did to
/// events, so the garden worked out again from the same log never reports twice (the way
/// `StreakChangeReport` remembers the streak). Saved as JSON, beside the garden and never in it.
/// It stays on the device: nothing here is sent.
struct GardenReport: Codable, Equatable {
    enum Milestone: String, Codable {
        case planted, grown, hadPlus
    }

    struct Plant: Codable, Hashable {
        let pot: Int
        let kind: PlantKind
        let plantedOn: DayStamp
    }

    /// A can poured from and not reported yet.
    struct Can: Codable, Equatable {
        /// The day that filled it. Nil for a can filled and emptied inside one settle.
        let day: DayStamp?
        var method: GardenEvent.WaterMethod
        var pots: Set<Int>
        var grew: Set<Int>
    }

    /// The view events capped at one a day.
    enum Cap: Codable, Hashable {
        case homeCard, locked
        case canOffer(GardenEvent.CanSurface)
        case trim(pot: Int)
    }

    private(set) var milestones: Set<Milestone>
    /// Plants already reported grown, so an undone day and a redone one grow them once.
    private var grown: Set<Plant>
    private var can: Can?
    private var reportedCan: DayStamp?
    private var seen: [Cap: DayStamp] = [:]
    /// The person properties last sent.
    private var person: GardenPersonState?
    private var condition: WallCondition

    /// The first read on a device: what the garden already is counts as reported.
    init(baseline garden: Garden) {
        var milestones: Set<Milestone> = []
        if !garden.plants.isEmpty { milestones.insert(.planted) }
        if garden.plants.values.contains(where: { $0.stage == .grown }) { milestones.insert(.grown) }
        if (garden.today != nil && !garden.isLocked) || !garden.plants.isEmpty { milestones.insert(.hadPlus) }
        self.milestones = milestones
        grown = Set(garden.plants.compactMap { pot, plant in
            plant.stage == .grown ? Plant(pot: pot, kind: plant.kind, plantedOn: plant.plantedOn) : nil
        })
        reportedCan = garden.hasPouredToday ? garden.can : nil
        condition = garden.wallCondition
        person = GardenPersonState(garden, milestones: milestones)
    }

    /// What `app_launched` sets.
    func person(of garden: Garden) -> GardenPersonState {
        GardenPersonState(garden, milestones: milestones)
    }

    /// `before` and `after` are the garden around `changes`; `today` is the calendar day, for
    /// the caps. With the switch off nothing is sent and nothing is remembered.
    mutating func record(
        _ moment: GardenMoment,
        changes: [GardenChange],
        before: Garden,
        after: Garden,
        today: DayStamp,
        switchIsOn: Bool
    ) -> GardenBatch {
        guard switchIsOn else { return GardenBatch() }
        let mode = Mode(after)
        var events: [GardenEvent] = []
        switch moment {
        case .saw(let sighting):
            events += saw(sighting, in: after, mode: mode, today: today)
        case .left:
            events += flushCan()
        case .trimmed(let pot):
            if mode == .open, let plant = after.plants[pot], firstToday(.trim(pot: pot), today: today) {
                events.append(.plantCut(.trim, plant.kind, stage: plant.stage))
            }
        case .set(let setting, let on):
            events.append(.settingSaved(setting, enabled: on))
        case .changed, .poured, .removed, .clearedDead:
            break
        }
        events += translate(changes, moment: moment, before: before, after: after)
        events += conditionEvents(changes, after: after)
        if mode == .open { milestones.insert(.hadPlus) }
        grown = grown.filter { key in
            after.plants[key.pot].map { $0.kind == key.kind && $0.plantedOn == key.plantedOn } ?? false
        }

        var batch = GardenBatch(events: events.filter(mode.allows))
        let state = GardenPersonState(after, milestones: milestones)
        // Without an event to ride, a change waits for the next one, or for `app_launched`.
        if state != person, !batch.events.isEmpty {
            batch.person = state
            person = state
        }
        return batch
    }

    // MARK: - What the garden did

    private mutating func translate(_ changes: [GardenChange], moment: GardenMoment, before: Garden, after: Garden) -> [GardenEvent] {
        var events: [GardenEvent] = []
        var seeds: [(reason: GardenEvent.SeedReason, amount: Int)] = []
        func earn(_ amount: Int, _ reason: GardenEvent.SeedReason) {
            if let index = seeds.firstIndex(where: { $0.reason == reason }) {
                seeds[index].amount += amount
            } else {
                seeds.append((reason, amount))
            }
        }
        if before.today == nil, after.today != nil { earn(Garden.starterSeeds, .start) }

        let pour: GardenEvent.WaterMethod = moment == .poured(.rain) ? .waterAll : .pour
        let fills = changes.indices.filter { changes[$0] == .canFilled }
        var tallying = false
        var canDay: DayStamp?
        var cans = 0
        for (index, change) in changes.enumerated() {
            switch change {
            case .seedsPaid(let amount, let reason):
                earn(amount, GardenEvent.SeedReason(reason))
            case .seedsTakenBack(let amount, let reason):
                earn(-amount, reason == .undone ? .undone : .corrected)
            case .watered(let pots, let source):
                // A can filled before this settle is `before`'s, one filled last is `after`'s, and
                // one filled and soaked inside it was never poured from by hand.
                let day = index < (fills.first ?? .max) ? before.can : index > (fills.last ?? .max) ? after.can : nil
                let method: GardenEvent.WaterMethod = switch source {
                case .poured: pour
                case .soakedIn: .soakedIn
                case .itself: .auto
                }
                let (flushed, counts) = pourFrom(day, pots: pots, method: method)
                events += flushed
                tallying = counts
                canDay = day
            case .grew(let pot, let kind, let stage):
                if tallying { can?.grew.insert(pot) }
                if stage == .grown, let plant = after.plants[pot] ?? before.plants[pot] {
                    let key = Plant(pot: pot, kind: kind, plantedOn: plant.plantedOn)
                    if grown.insert(key).inserted {
                        events.append(.plantGrown(kind, days: canDay.map { plant.plantedOn.days(to: $0) }))
                    }
                    milestones.insert(.grown)
                }
            case .shelfOpened(let shelf, let key):
                switch key {
                case .streak: events.append(.shelfUnlocked(shelf: shelf, by: .streak))
                case .seeds(let price): events.append(.shelfUnlocked(shelf: shelf, by: .seeds(price: price)))
                }
            case .planted(let pot, let kind, let price):
                let first = milestones.insert(.planted).inserted
                events.append(.plantPlanted(kind, price: price, shelf: pot / Garden.potsPerShelf + 1, seeds: after.seeds, first: first))
            case .removed(let pot, let kind, _):
                let stage = before.plants[pot]?.stage ?? .planted
                events.append(.plantCut(moment == .clearedDead ? .clearDead : .remove, kind, stage: stage))
            case .canBought:
                cans += 1
            case .canFilled, .waterTakenBack, .dried, .recovered, .wallDied, .revived:
                break
            }
        }
        if let owed = can {
            // Soaked in and poured by the garden are whole at once. A hand-poured can is done once
            // nothing is left to water from it, or once it is gone, unless an undo took it back.
            let isEmpty = owed.day == after.can && after.potsToWater.isEmpty
            let isGone = owed.day != after.can && !changes.contains { if case .waterTakenBack = $0 { true } else { false } }
            if owed.method <= .auto || isEmpty || isGone { events += flushCan() }
        }
        if cans > 0 {
            let missed = before.canOffer.map { GardenEvent.MissedDays($0.missedDays) }
            events.append(.canBought(cans: cans, missedDays: missed, keptStreak: after.isRunCovered, seeds: after.seeds))
        }
        let earned = seeds.filter { $0.amount != 0 }.map { GardenEvent.seedsChanged(amount: $0.amount, reason: $0.reason, seeds: after.seeds) }
        return earned + events
    }

    /// Adds `pots` to the can filled on `day`, first sending any other can still owed. False when
    /// this can was already reported.
    private mutating func pourFrom(_ day: DayStamp?, pots: [Int], method: GardenEvent.WaterMethod) -> ([GardenEvent], Bool) {
        if let day, day == reportedCan { return ([], false) }
        var events: [GardenEvent] = []
        if let owed = can, owed.day != day || day == nil {
            events = flushCan()
        }
        if var same = can {
            same.method = max(same.method, method)
            same.pots.formUnion(pots)
            can = same
        } else {
            can = Can(day: day, method: method, pots: Set(pots), grew: [])
        }
        return (events, true)
    }

    private mutating func flushCan() -> [GardenEvent] {
        guard let owed = can else { return [] }
        can = nil
        if let day = owed.day { reportedCan = day }
        guard !owed.pots.isEmpty else { return [] }
        return [.watered(method: owed.method, plantsWatered: owed.pots.count, plantsGrew: owed.grew.count)]
    }

    /// One event a change of the wall's condition, only for drying, dying and recovering: a
    /// planted seed or a cleared pot moves it without either.
    private mutating func conditionEvents(_ changes: [GardenChange], after: Garden) -> [GardenEvent] {
        let from = condition
        let to = after.wallCondition
        condition = to
        guard from != to, let reason = GardenEvent.ConditionReason(changes, from: from, to: to) else { return [] }
        var events: [GardenEvent] = [.conditionChanged(from: from, to: to, reason: reason, plantsAlive: after.plantsAlive)]
        let lost = changes.reduce(0) { lost, change in
            if case .wallDied(let plants) = change { lost + plants } else { lost }
        }
        if to == .dead, lost > 0 {
            events.append(.wallDied(plantsLost: lost, shelvesOpen: after.shelves, seeds: after.seeds))
        }
        return events
    }

    // MARK: - What came on screen

    private mutating func saw(_ sighting: GardenSighting, in garden: Garden, mode: Mode, today: DayStamp) -> [GardenEvent] {
        switch (sighting, mode) {
        case (.tab, .locked):
            guard firstToday(.locked, today: today) else { return [] }
            return [.lockedViewed(plantsAlive: garden.plantsAlive, seeds: garden.seeds, hadPlus: milestones.contains(.hadPlus))]
        case (.tab(let source), .open):
            return [.opened(source: source, wall: GardenEvent.Wall(garden))] + canOffer(.garden, in: garden, today: today)
        case (.homeCard, .open):
            let card: [GardenEvent] = firstToday(.homeCard, today: today) ? [.homeCardViewed(GardenEvent.Wall(garden))] : []
            return card + canOffer(.home, in: garden, today: today)
        case (.homeCardTapped(let action), .open):
            return [.homeCardTapped(action)]
        case (.seedRowCanOffer, .open):
            return canOffer(.seedRow, in: garden, today: today)
        case (.seedMenu, .open):
            let cheapest = PlantKind.allCases.map(\.row.price).min() ?? 0
            let blocked: GardenEvent.SeedMenuBlock = !garden.hasEmptyPot ? .noEmptyPot : garden.seeds < cheapest ? .notEnoughSeeds : .none
            return [.seedMenuOpened(seeds: garden.seeds, potsEmpty: garden.potCount - garden.plants.count, blocked: blocked)]
        case (.shelfZoomed(let shelf), .open):
            return [.shelfZoomed(shelf: shelf)]
        case (.shelfOffer(let offer), .open):
            return [.shelfOfferViewed(shelf: offer.shelf, price: offer.unlock.seeds, seeds: offer.seeds, daysLeft: offer.daysLeft)]
        case (_, .hidden), (_, .locked):
            return []
        }
    }

    private mutating func canOffer(_ surface: GardenEvent.CanSurface, in garden: Garden, today: DayStamp) -> [GardenEvent] {
        guard let offer = garden.canOffer, firstToday(.canOffer(surface), today: today) else { return [] }
        return [.canOfferViewed(surface, missedDays: GardenEvent.MissedDays(offer.missedDays), seeds: garden.seeds, canAfford: garden.seeds >= Garden.canPrice)]
    }

    /// True the first time `cap` is asked on `today`. Only today's marks are kept.
    private mutating func firstToday(_ cap: Cap, today: DayStamp) -> Bool {
        guard seen[cap] != today else { return false }
        seen = seen.filter { $0.value == today }
        seen[cap] = today
        return true
    }

    private enum Mode {
        case open, locked, hidden

        init(_ garden: Garden) {
            self = garden.isHidden ? .hidden : garden.isLocked ? .locked : .open
        }

        /// Hidden, only the setting. Without Plus, only seeds and the locked garden, and the setting.
        func allows(_ event: GardenEvent) -> Bool {
            switch (self, event) {
            case (.open, _), (_, .settingSaved), (.locked, .seedsChanged), (.locked, .lockedViewed): true
            default: false
            }
        }
    }
}

extension GardenEvent.Wall {
    init(_ garden: Garden) {
        self.init(
            plantsAlive: garden.plantsAlive,
            plantsDead: garden.plants.count - garden.plantsAlive,
            potsEmpty: garden.potCount - garden.plants.count,
            shelvesOpen: garden.shelves,
            seeds: garden.seeds,
            condition: garden.wallCondition,
            can: GardenEvent.CanLevel(garden)
        )
    }
}

extension GardenPersonState {
    init(_ garden: Garden, milestones: Set<GardenReport.Milestone>) {
        if garden.isHidden {
            self.init(state: .hidden, plantsAlive: nil, shelvesOpen: nil)
            return
        }
        let state: State = if garden.isLocked {
            .locked
        } else if garden.wallCondition == .dead, garden.plantsAlive == 0 {
            .dead
        } else if milestones.contains(.grown) {
            .grown
        } else if milestones.contains(.planted) {
            .planted
        } else {
            .none
        }
        self.init(state: state, plantsAlive: garden.plantsAlive, shelvesOpen: garden.shelves)
    }
}

private extension GardenEvent.SeedReason {
    init(_ reason: GardenChange.SeedReason) {
        switch reason {
        case .day: self = .day
        case .seventhDay: self = .seventhDay
        case .corrected: self = .corrected
        }
    }
}

private extension GardenEvent.ConditionReason {
    /// A fix in History or an undo wins; otherwise what moved the wall in the direction it moved.
    init?(_ changes: [GardenChange], from: WallCondition, to: WallCondition) {
        guard let before = from.step, let after = to.step else { return nil }
        let corrected = changes.contains { change in
            switch change {
            case .dried(_, .corrected), .dried(_, .undone), .recovered(_, .corrected), .revived: true
            default: false
            }
        }
        if corrected {
            self = .corrected
        } else if after > before {
            let missed = changes.contains { change in
                switch change {
                case .dried(_, .missedDay), .wallDied: true
                default: false
                }
            }
            guard missed else { return nil }
            self = .missedDay
        } else if changes.contains(where: Self.isCan) {
            self = .can
        } else if changes.contains(where: Self.isWatered) {
            self = .watered
        } else {
            return nil
        }
    }

    private static func isCan(_ change: GardenChange) -> Bool {
        if case .recovered(_, .boughtCan) = change { true } else { false }
    }

    private static func isWatered(_ change: GardenChange) -> Bool {
        switch change {
        case .recovered(_, .poured), .recovered(_, .soakedIn), .recovered(_, .itself): true
        default: false
        }
    }
}

extension Garden {
    /// Plants not dead, seeds in the soil included.
    var plantsAlive: Int { plants.values.count { !$0.isDead } }

    var wallCondition: WallCondition {
        let standing = plants.values.filter { !$0.isDead && !$0.isUnderground }
        guard let driest = standing.map(\.condition).max() else {
            return plants.values.contains(where: \.isDead) ? .dead : .resting
        }
        switch driest {
        case .fresh: return .fresh
        case .thirsty: return .thirsty
        case .wilting: return .wilting
        case .dried, .dead: return .dried
        }
    }
}
