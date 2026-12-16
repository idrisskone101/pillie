#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// `GardenReport` (ENG-301): what the garden did, read as events once each. Pure values only, so
/// `scripts/garden-rules/run.sh` runs this file on Linux. Names and properties as PostHog sees them
/// are proved in `GardenAnalyticsTests`.
struct GardenReportTests {
    private static let calendar = Calendar(identifier: .gregorian)

    /// Day `number` counted from December 1, 2026.
    private static func day(_ number: Int) -> DayStamp {
        DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: number)) ?? .distantPast, calendar: calendar)
    }

    /// A log from day 1, one letter a day: T on track, M missed, R rest.
    private static func log(_ pattern: String) -> [GardenDay] {
        var run = 0
        return pattern.enumerated().map { index, letter in
            let kind: GardenDay.Kind = letter == "T" ? .onTrack : letter == "M" ? .missed : .rest
            switch kind {
            case .onTrack: run += 1
            case .missed: run = 0
            case .rest: break
            }
            return GardenDay(day: day(index + 1), kind: kind, streak: run)
        }
    }

    /// The store's funnel without the app: every step goes through `record`, as `GardenStore.change` does.
    private struct Store {
        var garden: Garden
        var report: GardenReport
        var switchIsOn = true
        private(set) var sent: [GardenEvent] = []
        private(set) var people: [GardenPersonState] = []

        init(_ garden: Garden = Garden()) {
            self.garden = garden
            report = GardenReport(baseline: garden)
        }

        @discardableResult
        mutating func step(_ moment: GardenMoment, _ body: (inout Garden) -> [GardenChange] = { _ in [] }) -> [GardenEvent] {
            let before = garden
            let changes = body(&garden)
            let batch = report.record(moment, changes: changes, before: before, after: garden, today: garden.today ?? GardenReportTests.day(1), switchIsOn: switchIsOn)
            sent += batch.events
            people += batch.person.map { [$0] } ?? []
            return batch.events
        }

        /// Settles the whole log once for each day after the last one settled, as opening the app daily does.
        @discardableResult
        mutating func live(_ pattern: String, plus: Bool = true) -> [GardenEvent] {
            let days = GardenReportTests.log(pattern)
            var events: [GardenEvent] = []
            for end in days.indices where garden.today.map({ days[end].day > $0 }) ?? true {
                events += step(.changed) { $0.follow(Array(days[...end]), today: days[end].day, hasPlus: plus) }
            }
            return events
        }

        /// Settles `pattern` with its last day as today, once, as a fix in History or an undo does.
        @discardableResult
        mutating func settle(_ pattern: String) -> [GardenEvent] {
            step(.changed) { $0.follow(GardenReportTests.log(pattern), today: GardenReportTests.day(pattern.count), hasPlus: true) }
        }

        @discardableResult
        mutating func pour(_ pots: Int..., by pour: GardenPour = .can) -> [GardenEvent] {
            step(.poured(pour)) { garden in pots.flatMap { garden.pour($0) } }
        }

        @discardableResult
        mutating func plant(_ kind: PlantKind, in pot: Int) -> [GardenEvent] {
            step(.changed) { $0.plant(kind, in: pot) }
        }
    }

    // MARK: - Seeds

    @Test func aNewGardensFirstDayReportsTheHeadStartAndTheDaysSeed() {
        var store = Store()
        #expect(store.live("T") == [
            .seedsChanged(amount: 5, reason: .start, seeds: 6),
            .seedsChanged(amount: 1, reason: .day, seeds: 6),
        ])
    }

    @Test func theSeventhDayInARowPaysFourAndOpensTheSecondShelf() {
        var store = Store()
        store.live("TTTTTT")
        #expect(store.live("TTTTTTT") == [
            .seedsChanged(amount: 4, reason: .seventhDay, seeds: 15),
            .shelfUnlocked(shelf: 2, by: .streak),
        ])
    }

    @Test func settlingTwiceFromTheSameLogSendsNothingTheSecondTime() {
        var store = Store()
        store.live("TTT")
        store.plant(.daisy, in: 0)
        store.pour(0)
        #expect(store.settle("TTT") == [])
        #expect(store.settle("TTT") == [])
    }

    @Test func anUndoneDayTakesItsSeedBackAndARedoPaysItAgain() {
        var store = Store()
        store.live("TT")
        #expect(store.settle("TR") == [.seedsChanged(amount: -1, reason: .undone, seeds: 6)])
        #expect(store.settle("TT") == [.seedsChanged(amount: 1, reason: .day, seeds: 7)])
    }

    // MARK: - Planting, growing, cutting

    @Test func theFirstPlantIsFirstAndSetsThePlantedState() {
        var store = Store()
        store.live("T")
        #expect(store.plant(.daisy, in: 0) == [.plantPlanted(.daisy, price: 5, shelf: 1, seeds: 1, first: true)])
        #expect(store.people == [GardenPersonState(state: .planted, plantsAlive: 1, shelvesOpen: 1)])

        store.live("TTTTTTT")
        #expect(store.plant(.daisy, in: 6) == [.plantPlanted(.daisy, price: 5, shelf: 2, seeds: 5, first: false)])
    }

    @Test func aPlantReachingGrownIsReportedOnceAcrossAnUndoAndARedo() {
        var store = Store()
        store.live("T")
        store.plant(.daisy, in: 0)
        store.pour(0)
        store.live("TT")
        store.pour(0)
        store.live("TTT")
        store.pour(0)
        store.live("TTTT")
        #expect(store.pour(0) == [
            .plantGrown(.daisy, days: 3),
            .watered(method: .pour, plantsWatered: 1, plantsGrew: 1),
        ])
        #expect(store.people.last == GardenPersonState(state: .grown, plantsAlive: 1, shelvesOpen: 1))

        store.settle("TTTR")
        store.settle("TTTT")
        store.pour(0)
        #expect(store.sent.filter(Self.isGrown) == [.plantGrown(.daisy, days: 3)])
    }

    @Test func theShearsTrimOncePerPotADayAndRemoveAtTheSoil() {
        var store = Store()
        store.live("T")
        store.plant(.daisy, in: 0)
        store.pour(0)
        #expect(store.step(.trimmed(pot: 0)) == [.plantCut(.trim, .daisy, stage: .sprout)])
        #expect(store.step(.trimmed(pot: 0)) == [])
        #expect(store.step(.removed) { $0.remove(0) } == [.plantCut(.remove, .daisy, stage: .sprout)])
    }

    // MARK: - Watering

    @Test func aCanIsReportedOnceWhenItIsEmpty() {
        var store = Store()
        store.live("TTTTT")
        store.plant(.daisy, in: 0)
        store.plant(.daisy, in: 1)
        #expect(store.pour(0) == [])
        #expect(store.pour(1, by: .rain) == [.watered(method: .waterAll, plantsWatered: 2, plantsGrew: 2)])
    }

    @Test func aCanLeftPartPouredIsReportedWhenTheAppLeavesAndNeverAgain() {
        var store = Store()
        store.live("TTTTT")
        store.plant(.daisy, in: 0)
        store.plant(.daisy, in: 1)
        store.pour(0)
        #expect(store.step(.left) == [.watered(method: .pour, plantsWatered: 1, plantsGrew: 1)])
        #expect(store.pour(1) == [])
        #expect(store.step(.left) == [])

        store.settle("TTTTR")
        store.settle("TTTTT")
        store.pour(0, 1)
        #expect(store.sent.filter(Self.isWatered) == [.watered(method: .pour, plantsWatered: 1, plantsGrew: 1)])
    }

    @Test func aCanNobodyPouredIsReportedTheNextDayAsSoakedIn() {
        var store = Store()
        store.live("T")
        store.plant(.daisy, in: 0)
        #expect(store.live("TT") == [
            .seedsChanged(amount: 1, reason: .day, seeds: 2),
            .watered(method: .soakedIn, plantsWatered: 1, plantsGrew: 1),
        ])
    }

    @Test func aGardenThatWatersItselfReportsTheSettingAndItsCan() {
        var store = Store()
        store.live("T")
        store.plant(.daisy, in: 0)
        #expect(store.step(.set(.watersItself, on: true)) { $0.setWatersItself(true) } == [
            .settingSaved(.watersItself, enabled: true),
            .watered(method: .auto, plantsWatered: 1, plantsGrew: 1),
        ])
    }

    @Test func aPlantGrownByACanBetweenTheFirstAndLastFillOfOneSettleSendsNoDays() {
        var store = Store()
        store.live("T")
        store.plant(.daisy, in: 0)
        store.step(.set(.watersItself, on: true)) { $0.setWatersItself(true) }
        #expect(store.settle("TTTTT").filter(Self.isGrown) == [.plantGrown(.daisy, days: nil)])
    }

    // MARK: - The wall's condition

    @Test func missedDaysDryTheWallStepByStepAndTheFourthKillsIt() {
        var store = Store()
        store.live("T")
        store.plant(.daisy, in: 0)
        store.pour(0)
        store.live("TMMMMM")
        #expect(store.sent.filter(Self.isCondition) == [
            .conditionChanged(from: .fresh, to: .thirsty, reason: .missedDay, plantsAlive: 1),
            .conditionChanged(from: .thirsty, to: .wilting, reason: .missedDay, plantsAlive: 1),
            .conditionChanged(from: .wilting, to: .dried, reason: .missedDay, plantsAlive: 1),
            .conditionChanged(from: .dried, to: .dead, reason: .missedDay, plantsAlive: 0),
        ])
        #expect(store.sent.filter(Self.isWallDied) == [.wallDied(plantsLost: 1, shelvesOpen: 1, seeds: 1)])
        #expect(store.people.last == GardenPersonState(state: .dead, plantsAlive: 0, shelvesOpen: 1))
        #expect(store.step(.clearedDead) { $0.remove(0) } == [.plantCut(.clearDead, .daisy, stage: .sprout)])
    }

    @Test func aDayCorrectedInHistorySendsCorrectedOnce() {
        var store = Store()
        store.live("T")
        store.plant(.daisy, in: 0)
        store.pour(0)
        store.live("TTT")
        let fixed = store.settle("TMT")
        #expect(fixed.filter(Self.isCondition) == [
            .conditionChanged(from: .fresh, to: .thirsty, reason: .corrected, plantsAlive: 1),
        ])
        #expect(store.settle("TMT") == [])
        #expect(store.sent.filter(Self.isCondition).count == 1)
    }

    @Test func aBoughtCanReportsItsCountAndLiftsTheWall() {
        var store = Store()
        store.live("TTTTTTTTT")
        store.plant(.daisy, in: 0)
        store.pour(0)
        store.live("TTTTTTTTTMT")
        #expect(store.step(.saw(.tab(.tab))) == [
            .opened(source: .tab, wall: GardenEvent.Wall(plantsAlive: 1, plantsDead: 0, potsEmpty: 9, shelvesOpen: 2, seeds: 13, condition: .thirsty, can: .full)),
            .canOfferViewed(.garden, missedDays: GardenEvent.MissedDays(1), seeds: 13, canAfford: true),
        ])
        #expect(store.step(.changed) { $0.buyCans(1) } == [
            .canBought(cans: 1, missedDays: GardenEvent.MissedDays(1), keptStreak: true, seeds: 3),
            .conditionChanged(from: .thirsty, to: .fresh, reason: .can, plantsAlive: 1),
        ])
    }

    @Test func theCanReadsPartOnceSomePlantDrankFromIt() {
        var store = Store()
        store.live("TTTTT")
        store.plant(.daisy, in: 0)
        store.plant(.daisy, in: 1)
        #expect(GardenEvent.Wall(store.garden).can == .full)
        store.pour(0)
        #expect(GardenEvent.Wall(store.garden).can == .part)
        store.pour(1)
        #expect(GardenEvent.Wall(store.garden).can == .empty)
    }

    @Test func missedDaysStopAtThree() {
        #expect(GardenEvent.MissedDays(1).value == 1)
        #expect(GardenEvent.MissedDays(3).value == 3)
        #expect(GardenEvent.MissedDays(9).value == 3)

        var store = Store()
        store.live("TTTTTTTTTTTTT")
        store.plant(.daisy, in: 0)
        store.pour(0)
        store.live("TTTTTTTTTTTTTMMMT")
        #expect(store.step(.saw(.homeCard)).last == .canOfferViewed(.home, missedDays: GardenEvent.MissedDays(3), seeds: 17, canAfford: true))
    }

    // MARK: - Looks, capped

    @Test func theHomeCardAndItsCanOfferAreReportedOnceADay() {
        var store = Store()
        store.live("TTTTMT")
        #expect(store.step(.saw(.homeCard)) == [
            .homeCardViewed(GardenEvent.Wall(plantsAlive: 0, plantsDead: 0, potsEmpty: 5, shelvesOpen: 1, seeds: 10, condition: .resting, can: .full)),
            .canOfferViewed(.home, missedDays: GardenEvent.MissedDays(1), seeds: 10, canAfford: true),
        ])
        #expect(store.step(.saw(.homeCard)) == [])
        #expect(store.step(.saw(.seedRowCanOffer)) == [.canOfferViewed(.seedRow, missedDays: GardenEvent.MissedDays(1), seeds: 10, canAfford: true)])
        #expect(store.step(.saw(.seedRowCanOffer)) == [])

        store.live("TTTTMTT")
        #expect(store.step(.saw(.homeCard)) == [
            .homeCardViewed(GardenEvent.Wall(plantsAlive: 0, plantsDead: 0, potsEmpty: 5, shelvesOpen: 1, seeds: 11, condition: .resting, can: .full)),
        ])
    }

    @Test func theSeedMenuSaysWhatBlocksPlanting() {
        var store = Store()
        store.live("T")
        #expect(store.step(.saw(.seedMenu)) == [.seedMenuOpened(seeds: 6, potsEmpty: 5, blocked: .none)])
        store.plant(.daisy, in: 0)
        #expect(store.step(.saw(.seedMenu)) == [.seedMenuOpened(seeds: 1, potsEmpty: 4, blocked: .notEnoughSeeds)])
    }

    @Test func aShelfOfferAndAShelfBoughtWithSeeds() {
        var store = Store()
        store.live("TTTTTTTTTTTT")
        store.garden.debugSet(seeds: 25)
        let offer = ShelfOffer(shelf: 3, unlock: GardenShelf.Unlock(streak: 14, seeds: 25), daysLeft: 2, seeds: 25)
        #expect(store.step(.saw(.shelfOffer(offer))) == [.shelfOfferViewed(shelf: 3, price: 25, seeds: 25, daysLeft: 2)])
        #expect(store.step(.changed) { $0.buyNextShelf() } == [.shelfUnlocked(shelf: 3, by: .seeds(price: 25))])
        #expect(store.step(.saw(.shelfZoomed(shelf: 3))) == [.shelfZoomed(shelf: 3)])
    }

    // MARK: - Switch off, hidden, locked

    @Test func withTheSwitchOffNothingIsSentOrRemembered() {
        var store = Store()
        store.switchIsOn = false
        let baseline = store.report
        store.live("TTTTTTT")
        store.plant(.daisy, in: 0)
        store.pour(0)
        store.step(.saw(.tab(.tab)))
        store.step(.set(.watersItself, on: true)) { $0.setWatersItself(true) }
        #expect(store.sent == [])
        #expect(store.people == [])
        #expect(store.report == baseline)

        store.switchIsOn = true
        #expect(store.step(.saw(.seedMenu)) == [.seedMenuOpened(seeds: 10, potsEmpty: 9, blocked: .none)])
    }

    @Test func aHiddenGardenSendsOnlyTheSettingAndItsState() {
        var store = Store()
        store.live("T")
        store.plant(.daisy, in: 0)
        #expect(store.step(.set(.hidden, on: true)) { $0.setHidden(true, days: Self.log("T"), today: Self.day(1)) } == [
            .settingSaved(.hidden, enabled: true),
        ])
        #expect(store.people.last == GardenPersonState(state: .hidden, plantsAlive: nil, shelvesOpen: nil))
        let sentBefore = store.sent.count
        store.live("TTTTTTT")
        store.step(.saw(.tab(.tab)))
        store.step(.saw(.homeCard))
        store.step(.left)
        #expect(store.sent.count == sentBefore)
    }

    @Test func withoutPlusOnlyTheLockedGardenAndSeedsAreSent() {
        var store = Store()
        #expect(store.live("T", plus: false) == [
            .seedsChanged(amount: 5, reason: .start, seeds: 6),
            .seedsChanged(amount: 1, reason: .day, seeds: 6),
        ])
        #expect(store.people == [GardenPersonState(state: .locked, plantsAlive: 0, shelvesOpen: 1)])
        #expect(store.step(.saw(.tab(.homeCard))) == [.lockedViewed(plantsAlive: 0, seeds: 6, hadPlus: false)])
        #expect(store.step(.saw(.tab(.tab))) == [])
        #expect(store.step(.saw(.homeCard)) == [])
        #expect(store.step(.saw(.seedMenu)) == [])
        #expect(store.live("TTTTTTT", plus: false) == [
            .seedsChanged(amount: 1, reason: .day, seeds: 7),
            .seedsChanged(amount: 1, reason: .day, seeds: 8),
            .seedsChanged(amount: 1, reason: .day, seeds: 9),
            .seedsChanged(amount: 1, reason: .day, seeds: 10),
            .seedsChanged(amount: 1, reason: .day, seeds: 11),
            .seedsChanged(amount: 4, reason: .seventhDay, seeds: 15),
        ])
    }

    @Test func aGardenThatHadPlusSaysSoWhenLocked() {
        var store = Store()
        store.live("T")
        store.plant(.daisy, in: 0)
        store.live("TT", plus: false)
        #expect(store.step(.saw(.tab(.tab))) == [.lockedViewed(plantsAlive: 1, seeds: 2, hadPlus: true)])
    }

    // MARK: - The first read

    @Test func theFirstReadOfAnExistingGardenOnlyStoresABaseline() {
        var garden = Garden()
        garden.follow(Self.log("T"), today: Self.day(1), hasPlus: true)
        garden.plant(.daisy, in: 0)
        garden.pour(0)
        garden.follow(Self.log("TMM"), today: Self.day(3), hasPlus: true)
        var store = Store(garden)
        #expect(store.settle("TMM") == [])
        #expect(store.step(.left) == [])
        #expect(store.report.person(of: store.garden) == GardenPersonState(state: .planted, plantsAlive: 1, shelvesOpen: 1))
        #expect(store.live("TMMM") == [.conditionChanged(from: .thirsty, to: .wilting, reason: .missedDay, plantsAlive: 1)])
    }

    private static func isGrown(_ event: GardenEvent) -> Bool {
        if case .plantGrown = event { true } else { false }
    }

    private static func isWatered(_ event: GardenEvent) -> Bool {
        if case .watered = event { true } else { false }
    }

    private static func isCondition(_ event: GardenEvent) -> Bool {
        if case .conditionChanged = event { true } else { false }
    }

    private static func isWallDied(_ event: GardenEvent) -> Bool {
        if case .wallDied = event { true } else { false }
    }

    @Test func aReportSurvivesBeingSavedAndRead() throws {
        var store = Store()
        store.live("TTTTT")
        store.plant(.daisy, in: 0)
        store.plant(.daisy, in: 1)
        store.pour(0)
        store.step(.saw(.homeCard))
        let saved = try JSONDecoder().decode(GardenReport.self, from: JSONEncoder().encode(store.report))
        #expect(saved == store.report)
    }
}
#endif
