#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// One test per rule in the garden's edge-case table, named after its row. Pure values only, so
/// `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenTests {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let fortnight = String(repeating: "T", count: 14)

    /// Day `number` counted from December 1, 2026.
    private static func day(_ number: Int) -> DayStamp {
        DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: number)) ?? .distantPast, calendar: calendar)
    }

    /// A log from day 1, one letter a day: T on track, M missed, R rest. The streak counts the
    /// way the app's does: a rest day neither adds nor ends it.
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

    /// Opens the app once a day through `pattern`, from the day after the garden last settled,
    /// working out the whole log each time as the store does. The last letter is today.
    /// Returns what the last day's settle did.
    @discardableResult
    private static func live(_ pattern: String, plus: Bool = true, _ garden: inout Garden) -> [GardenChange] {
        let days = log(pattern)
        var changes: [GardenChange] = []
        for end in days.indices where garden.today.map({ days[end].day > $0 }) ?? true {
            changes = garden.follow(Array(days[...end]), today: days[end].day, hasPlus: plus)
        }
        return changes
    }

    /// `pattern`'s days with `pattern`'s last day as today, for the calls that settle as they go.
    @discardableResult
    private static func hide(_ on: Bool, at pattern: String, _ garden: inout Garden) -> [GardenChange] {
        garden.setHidden(on, days: log(pattern), today: day(pattern.count))
    }

    /// `pattern` lived, then a daisy planted in pot 0 and poured.
    private static func daisy(after pattern: String) -> Garden {
        var garden = Garden()
        live(pattern, &garden)
        garden.plant(.daisy, in: 0)
        garden.pour(0)
        return garden
    }

    // MARK: - Starting out

    @Test("First visit, nothing planted")
    func firstVisitNothingPlanted() {
        var garden = Garden()
        #expect(garden.seeds == 5)
        #expect(garden.shelves == 1)
        #expect(garden.potCount == 5)
        #expect(garden.water == .empty)
        #expect(garden.canAfford(.daisy))
        #expect(!garden.canAfford(.tulip))
        #expect(!garden.canPlant(.daisy, in: 0))
        let changes = Self.live("R", &garden)
        #expect(changes == [])
        #expect(garden.canPlant(.daisy, in: 4))
        #expect(!garden.canPlant(.daisy, in: 5))
    }

    @Test("A full can and nothing planted")
    func aFullCanAndNothingPlanted() {
        var garden = Garden()
        Self.live("T", &garden)
        let poured = garden.pourAll()
        #expect(poured == [])
        #expect(garden.water == .full)
    }

    @Test("Updating with a streak already running")
    func updatingWithAStreakAlreadyRunning() {
        var garden = Garden()
        let changes = garden.settle([GardenDay(day: Self.day(20), kind: .onTrack, streak: 20)], today: Self.day(20))
        #expect(changes == [
            .seedsPaid(1, reason: .day),
            .canFilled,
            .shelfOpened(shelf: 2, by: .streak),
            .shelfOpened(shelf: 3, by: .streak),
        ])
        #expect(garden.shelves == 3)
        #expect(garden.seeds == 6)
    }

    @Test("First visit during a break week")
    func firstVisitDuringABreakWeek() {
        var garden = Garden()
        Self.live("R", &garden)
        let planted = garden.plant(.daisy, in: 0)
        #expect(planted == [.planted(pot: 0, kind: .daisy, price: 5)])
        #expect(garden.seeds == 0)
        Self.live("RR", &garden)
        #expect(garden.plants[0]?.stage == .planted)
        Self.live("RRT", &garden)
        garden.pour(0)
        #expect(garden.plants[0]?.stage == .sprout)
    }

    // MARK: - An ordinary day

    @Test("Pill taken")
    func pillTaken() {
        var garden = Garden()
        let changes = garden.settle(Self.log("T"), today: Self.day(1))
        #expect(changes == [.seedsPaid(1, reason: .day), .canFilled])
        #expect(garden.seeds == 6)
        #expect(garden.water == .full)
    }

    @Test("Every seventh day in a row")
    func everySeventhDayInARow() {
        var garden = Garden()
        let changes = Self.live("TTTTTTT", &garden)
        #expect(changes == [.seedsPaid(4, reason: .seventhDay), .canFilled, .shelfOpened(shelf: 2, by: .streak)])
        #expect(garden.seeds == 15)
    }

    @Test("Water never poured, or half poured")
    func waterNeverPouredOrHalfPoured() {
        var garden = Garden()
        Self.live("TTTTT", &garden)
        garden.plant(.daisy, in: 0)
        garden.plant(.daisy, in: 1)
        garden.pour(0)
        let changes = Self.live("TTTTTR", &garden)
        #expect(changes == [.watered(pots: [1], by: .soakedIn), .grew(pot: 1, kind: .daisy, to: .sprout)])
        #expect(garden.plants[0]?.stage == .sprout)
        #expect(garden.plants[1]?.stage == .sprout)
        #expect(garden.water == .empty)
    }

    @Test("Pill logged from the notification")
    func pillLoggedFromTheNotification() {
        var garden = Garden()
        Self.live("R", &garden)
        let changes = garden.settle(Self.log("T"), today: Self.day(1))
        #expect(changes == [.seedsPaid(1, reason: .day), .canFilled])
        #expect(garden.water == .full)
    }

    @Test("Empty can dragged anyway")
    func emptyCanDraggedAnyway() {
        var garden = Self.daisy(after: "T")
        Self.live("TR", &garden)
        let poured = garden.pour(0)
        #expect(poured == [])
        #expect(garden.water == .empty)
        #expect(garden.plants[0]?.stage == .sprout)
    }

    @Test("Water on a watered plant, an empty pot or a dead plant")
    func waterOnAWateredPlantAnEmptyPotOrADeadPlant() {
        var garden = Self.daisy(after: "T")
        let onWatered = garden.pour(0)
        let onEmpty = garden.pour(1)
        #expect(onWatered == [])
        #expect(onEmpty == [])
        #expect(garden.plants[0]?.stage == .sprout)

        Self.live("TMMMMRT", &garden)
        #expect(garden.plants[0]?.condition == .dead)
        let onDead = garden.pour(0)
        let onAll = garden.pourAll()
        #expect(onDead == [])
        #expect(onAll == [])
        #expect(garden.plants[0]?.condition == .dead)
    }

    @Test("Pill undone on Home")
    func pillUndoneOnHome() {
        var garden = Self.daisy(after: "T")
        #expect(garden.seeds == 1)
        let undone = garden.settle(Self.log("R"), today: Self.day(1))
        #expect(undone == [.seedsTakenBack(1, reason: .undone), .waterTakenBack(pots: [0])])
        #expect(garden.seeds == 0)
        #expect(garden.plants[0]?.stage == .planted)
        #expect(garden.water == .empty)

        let retaken = garden.settle(Self.log("T"), today: Self.day(1))
        #expect(retaken == [.seedsPaid(1, reason: .day), .canFilled])
        let poured = garden.pour(0)
        #expect(poured == [.watered(pots: [0], by: .poured), .grew(pot: 0, kind: .daisy, to: .sprout)])
        #expect(garden.seeds == 1)
        #expect(garden.plants[0]?.stage == .sprout)
    }

    @Test("Pill undone on Home, after its seed was spent")
    func pillUndoneOnHomeAfterItsSeedWasSpent() {
        var garden = Garden()
        Self.live("TTTTT", &garden)
        garden.plant(.tulip, in: 0)
        #expect(garden.seeds == 0)
        let undone = garden.settle(Self.log("TTTTR"), today: Self.day(5))
        #expect(undone == [.seedsTakenBack(1, reason: .undone)])
        #expect(garden.seeds == 0)
        let retaken = garden.settle(Self.log("TTTTT"), today: Self.day(5))
        #expect(retaken == [.seedsPaid(1, reason: .day), .canFilled])
        #expect(garden.seeds == 0)
    }

    @Test("A past day fixed in History, or caught up late")
    func aPastDayFixedInHistory() {
        var garden = Self.daisy(after: "T")
        Self.live("TMT", &garden)
        #expect(garden.seeds == 2)
        #expect(garden.plants[0]?.condition == .thirsty)

        let taken = garden.settle(Self.log("TTT"), today: Self.day(3))
        #expect(taken == [.seedsPaid(1, reason: .corrected), .recovered(plants: 1, by: .corrected)])
        #expect(garden.seeds == 3)
        #expect(garden.plants[0]?.condition == .fresh)
        let takenAgain = garden.settle(Self.log("TTT"), today: Self.day(3))
        #expect(takenAgain == [])

        let missed = garden.settle(Self.log("TMT"), today: Self.day(3))
        #expect(missed == [.seedsTakenBack(1, reason: .corrected), .dried(plants: 1, by: .corrected)])
        #expect(garden.seeds == 2)
        #expect(garden.plants[0]?.condition == .thirsty)
    }

    @Test("A past day fixed in History brings a dead wall back")
    func aPastDayFixedInHistoryBringsADeadWallBack() {
        var garden = Self.daisy(after: "T")
        Self.live("TMMMMR", &garden)
        #expect(garden.plants[0]?.condition == .dead)
        let changes = garden.settle(Self.log("TMTMMR"), today: Self.day(6))
        #expect(changes == [.seedsPaid(1, reason: .corrected), .revived(plants: 1)])
        #expect(garden.plants[0]?.condition == .dried)
    }

    @Test("A past day fixed in History after a can covered it")
    func aPastDayFixedInHistoryAfterACanCoveredIt() {
        var garden = Self.daisy(after: "TTTTTTT")
        Self.live("TTTTTTTMMR", &garden)
        garden.buyCan()
        #expect(garden.plants[0]?.condition == .thirsty)
        let changes = garden.settle(Self.log("TTTTTTTTMR"), today: Self.day(10))
        #expect(changes == [.seedsPaid(1, reason: .corrected)])
        #expect(garden.coveredDays == [])
        #expect(garden.seeds == 1)
        #expect(garden.plants[0]?.condition == .thirsty)
    }

    @Test("A day marked as skipped")
    func aDayMarkedAsSkipped() {
        var garden = Self.daisy(after: "T")
        let before = garden.plants[0]
        let changes = Self.live("TRR", &garden)
        #expect(changes == [])
        #expect(garden.plants[0] == before)
        #expect(garden.seeds == 1)
    }

    // MARK: - Missed days

    @Test("One missed day")
    func oneMissedDay() {
        var garden = Self.daisy(after: "TTTTTTT")
        #expect(garden.seeds == 10)
        let changes = Self.live("TTTTTTTMR", &garden)
        #expect(changes == [.dried(plants: 1, by: .missedDay)])
        #expect(garden.plants[0]?.condition == .thirsty)
        #expect(garden.water == .empty)
        #expect(garden.canOffer == CanOffer(days: [Self.day(8)]))
        #expect(garden.isRunCovered == false)

        let bought = garden.buyCan()
        #expect(bought == [.canBought(covering: Self.day(8)), .recovered(plants: 1, by: .boughtCan)])
        #expect(garden.seeds == 0)
        #expect(garden.coveredDays == [Self.day(8)])
        #expect(garden.plants[0]?.condition == .fresh)
        #expect(garden.plants[0]?.stage == .sprout)
        #expect(garden.canOffer == nil)
        #expect(garden.isRunCovered)
        Self.live("TTTTTTTMRTT", &garden)
        #expect(garden.isRunCovered == false)
    }

    @Test("Two missed days")
    func twoMissedDays() {
        var garden = Self.daisy(after: Self.fortnight)
        #expect(garden.seeds == 20)
        Self.live(Self.fortnight + "MMR", &garden)
        #expect(garden.plants[0]?.condition == .wilting)
        #expect(garden.canOffer == CanOffer(days: [Self.day(15), Self.day(16)]))

        let first = garden.buyCan()
        #expect(first == [.canBought(covering: Self.day(15)), .recovered(plants: 1, by: .boughtCan)])
        #expect(garden.plants[0]?.condition == .thirsty)
        #expect(garden.canOffer == CanOffer(days: [Self.day(16)]))

        let second = garden.buyCan()
        #expect(second == [.canBought(covering: Self.day(16)), .recovered(plants: 1, by: .boughtCan)])
        #expect(garden.plants[0]?.condition == .fresh)
        #expect(garden.coveredDays == [Self.day(15), Self.day(16)])
        #expect(garden.seeds == 0)
    }

    @Test("Two missed days: both cans in one purchase")
    func twoMissedDaysBothCansInOnePurchase() {
        var garden = Self.daisy(after: Self.fortnight)
        Self.live(Self.fortnight + "MMR", &garden)
        let bought = garden.buyCans(2)
        #expect(bought == [
            .canBought(covering: Self.day(15)), .recovered(plants: 1, by: .boughtCan),
            .canBought(covering: Self.day(16)), .recovered(plants: 1, by: .boughtCan),
        ])
        #expect(garden.seeds == 0)
        #expect(garden.plants[0]?.condition == .fresh)
        #expect(garden.canOffer == nil)
        #expect(garden.isRunCovered)
    }

    @Test("Two missed days: seeds for one can buy neither of two")
    func twoMissedDaysSeedsForOneCanBuyNeitherOfTwo() {
        var garden = Self.daisy(after: Self.fortnight)
        Self.live(Self.fortnight + "MMR", &garden)
        garden.debugSet(seeds: 15)
        #expect(garden.buyCans(2) == [])
        #expect(garden.buyCans(3) == [])
        #expect(garden.seeds == 15)
        #expect(garden.coveredDays == [])
        #expect(garden.buyCans(1) == [.canBought(covering: Self.day(15)), .recovered(plants: 1, by: .boughtCan)])
        #expect(garden.seeds == 5)
    }

    @Test("Two missed days, one of them lived hidden: a can covers only the one the plants felt")
    func twoMissedDaysOneOfThemLivedHidden() {
        var garden = Self.daisy(after: Self.fortnight)
        Self.hide(true, at: Self.fortnight, &garden)
        Self.live(Self.fortnight + "M", &garden)
        Self.hide(false, at: Self.fortnight + "MM", &garden)
        Self.live(Self.fortnight + "MMR", &garden)
        #expect(garden.plants[0]?.condition == .thirsty)
        #expect(garden.missedDays == 1)
        #expect(garden.canOffer == CanOffer(days: [Self.day(16)]))
        let bought = garden.buyCan()
        #expect(bought == [.canBought(covering: Self.day(16)), .recovered(plants: 1, by: .boughtCan)])
        #expect(garden.canOffer == nil)
        #expect(garden.isRunCovered == false)
    }

    @Test("Three missed days")
    func threeMissedDays() {
        var garden = Self.daisy(after: Self.fortnight)
        Self.live(Self.fortnight + "MMMR", &garden)
        #expect(garden.plants[0]?.condition == .dried)
        #expect(garden.canOffer == CanOffer(days: [Self.day(15), Self.day(16), Self.day(17)]))
        let first = garden.buyCan()
        #expect(first == [.canBought(covering: Self.day(15)), .recovered(plants: 1, by: .boughtCan)])
        #expect(garden.plants[0]?.condition == .wilting)
        garden.buyCan()
        #expect(garden.plants[0]?.condition == .thirsty)
        #expect(garden.canOffer == CanOffer(days: [Self.day(17)]))
    }

    @Test("Four missed days")
    func fourMissedDays() {
        var garden = Self.daisy(after: Self.fortnight)
        Self.live(Self.fortnight + "M", &garden)
        garden.plant(.daisy, in: 1)
        let changes = Self.live(Self.fortnight + "MMMMR", &garden)
        #expect(changes == [.wallDied(plants: 1)])
        #expect(garden.plants[0]?.condition == .dead)
        #expect(garden.plants[1]?.condition == .fresh)
        #expect(garden.canOffer == nil)
        #expect(garden.buyCan() == [])

        Self.live(Self.fortnight + "MMMMRTT", &garden)
        let poured = garden.pour(0)
        #expect(poured == [])
        #expect(garden.plants[0]?.condition == .dead)
        #expect(garden.plants[1]?.stage == .sprout)
    }

    @Test("Four missed days: a covered day does not count")
    func fourMissedDaysACoveredDayDoesNotCount() {
        var garden = Self.daisy(after: Self.fortnight)
        Self.live(Self.fortnight + "MMMR", &garden)
        garden.buyCan()
        let changes = Self.live(Self.fortnight + "MMMMR", &garden)
        #expect(changes == [.dried(plants: 1, by: .missedDay)])
        #expect(garden.plants[0]?.condition == .dried)
    }

    @Test("Seeds and bulbs still underground")
    func seedsAndBulbsStillUnderground() {
        var garden = Garden()
        Self.live("TTTTTM", &garden)
        garden.plant(.tulip, in: 0)
        Self.live("TTTTTMMMMR", &garden)
        #expect(garden.plants[0]?.stage == .planted)
        #expect(garden.plants[0]?.condition == .fresh)
    }

    @Test("Not enough seeds for a can")
    func notEnoughSeedsForACan() {
        var garden = Self.daisy(after: "T")
        Self.live("TMR", &garden)
        #expect(garden.canOffer != nil)
        let bought = garden.buyCan()
        #expect(bought == [])
        #expect(garden.seeds == 1)
        #expect(garden.coveredDays == [])
        #expect(garden.plants[0]?.condition == .thirsty)
    }

    @Test("Pill taken first, after missed days")
    func pillTakenFirstAfterMissedDays() {
        var garden = Garden()
        Self.live("TMT", &garden)
        #expect(garden.canOffer == CanOffer(days: [Self.day(2)]))
        #expect(garden.water == .full)
        Self.live("TMTT", &garden)
        #expect(garden.canOffer == nil)
        #expect(garden.buyCan() == [])
    }

    @Test("No missed day")
    func noMissedDay() {
        var garden = Garden()
        #expect(garden.canOffer == nil)
        Self.live("TTTTTTTTTTR", &garden)
        #expect(garden.canOffer == nil)
        let bought = garden.buyCan()
        #expect(bought == [])
        #expect(garden.seeds == 18)
    }

    @Test("A break week in the middle of missed days")
    func aBreakWeekInTheMiddleOfMissedDays() {
        var garden = Self.daisy(after: Self.fortnight)
        Self.live(Self.fortnight + "MMRRMM", &garden)
        #expect(garden.plants[0]?.condition == .dried)
        let changes = Self.live(Self.fortnight + "MMRRMMM", &garden)
        #expect(changes == [.wallDied(plants: 1)])
        #expect(garden.plants[0]?.condition == .dead)
    }

    @Test("Coming back after a long time")
    func comingBackAfterALongTime() {
        var garden = Self.daisy(after: "T")
        let changes = garden.settle(Self.log("T" + String(repeating: "M", count: 10) + "R"), today: Self.day(12))
        #expect(changes == [
            .dried(plants: 1, by: .missedDay),
            .dried(plants: 1, by: .missedDay),
            .dried(plants: 1, by: .missedDay),
            .wallDied(plants: 1),
        ])
        #expect(garden.plants[0]?.condition == .dead)
        #expect(garden.canOffer == nil)
    }

    @Test("Waters itself, then a missed day")
    func watersItselfThenAMissedDay() {
        var garden = Garden()
        Self.live("T", &garden)
        garden.plant(.daisy, in: 0)
        let turnedOn = garden.setWatersItself(true)
        #expect(turnedOn == [.watered(pots: [0], by: .itself), .grew(pot: 0, kind: .daisy, to: .sprout)])
        let changes = Self.live("TMR", &garden)
        #expect(changes == [.dried(plants: 1, by: .missedDay)])
        #expect(garden.plants[0]?.condition == .thirsty)
        #expect(garden.canOffer == CanOffer(days: [Self.day(2)]))
    }

    // MARK: - Seeds

    @Test("Not enough seeds for a plant")
    func notEnoughSeedsForAPlant() {
        var garden = Garden()
        Self.live("R", &garden)
        #expect(!garden.canAfford(.tulip))
        let planted = garden.plant(.tulip, in: 0)
        #expect(planted == [])
        #expect(garden.seeds == 5)
        #expect(garden.plants.isEmpty)
    }

    @Test("Every pot full")
    func everyPotFull() {
        var garden = Garden()
        garden.settle(Self.log(String(repeating: "TTTTTTM", count: 5)), today: Self.day(35))
        #expect(garden.seeds == 35)
        #expect(garden.potCount == 5)
        for pot in 0..<5 { garden.plant(.daisy, in: pot) }
        #expect(garden.seeds == 10)
        var refused = 0
        for pot in -1...5 where garden.plant(.daisy, in: pot).isEmpty { refused += 1 }
        #expect(refused == 7)
        #expect(garden.seeds == 10)
    }

    @Test("Packet dropped on a taken pot, or off the shelf")
    func packetDroppedOnATakenPotOrOffTheShelf() {
        var garden = Garden()
        Self.live("TTTTT", &garden)
        garden.plant(.daisy, in: 0)
        let onTaken = garden.plant(.daisy, in: 0)
        let offShelf = garden.plant(.daisy, in: 5)
        let belowShelf = garden.plant(.daisy, in: -1)
        #expect(onTaken == [])
        #expect(offShelf == [])
        #expect(belowShelf == [])
        #expect(garden.seeds == 5)
    }

    @Test("Planting while the garden is wilting or resting")
    func plantingWhileTheGardenIsWiltingOrResting() {
        var garden = Self.daisy(after: "TTTTTTT")
        Self.live("TTTTTTTMMR", &garden)
        #expect(garden.plants[0]?.condition == .wilting)
        let planted = garden.plant(.daisy, in: 1)
        #expect(planted == [.planted(pot: 1, kind: .daisy, price: 5)])
        Self.live("TTTTTTTMMMR", &garden)
        #expect(garden.plants[1]?.stage == .planted)
        #expect(garden.plants[1]?.condition == .fresh)
        #expect(garden.plants[0]?.condition == .dried)
    }

    @Test("72 kinds in one menu")
    func seventyTwoKindsInOneMenu() {
        let kinds = PlantKind.allCases
        #expect(kinds.count == 72)
        #expect(Set(kinds.map(\.row.price)).isSubset(of: [5, 10, 20]))
        #expect(kinds.filter { $0.row.group == .flowers }.count == 36)
        #expect(kinds.filter { $0.row.group == .food }.count == 24)
        #expect(kinds.filter { $0.row.group == .herbs }.count == 12)
    }

    // MARK: - Shelves

    @Test("Locked shelf tapped")
    func lockedShelfTapped() {
        var garden = Garden()
        garden.settle(Self.log(String(repeating: "TTTTTTM", count: 37)), today: Self.day(259))
        #expect(garden.seeds == 227)
        #expect(garden.shelves == 1)
        var opened: [GardenChange] = []
        for _ in 1...5 { opened += garden.buyNextShelf() }
        #expect(opened == [
            .shelfOpened(shelf: 2, by: .seeds(15)),
            .shelfOpened(shelf: 3, by: .seeds(25)),
            .shelfOpened(shelf: 4, by: .seeds(40)),
            .shelfOpened(shelf: 5, by: .seeds(60)),
            .shelfOpened(shelf: 6, by: .seeds(85)),
        ])
        #expect(garden.seeds == 2)
        #expect(garden.potCount == 30)
        #expect(garden.nextShelf == nil)
    }

    @Test("Not enough seeds for the shelf")
    func notEnoughSeedsForTheShelf() {
        var garden = Garden()
        Self.live("T", &garden)
        #expect(garden.nextShelf == GardenShelf.Unlock(streak: 7, seeds: 15))
        let bought = garden.buyNextShelf()
        #expect(bought == [])
        #expect(garden.seeds == 6)
        #expect(garden.shelves == 1)
    }

    @Test("Shelf opened by the streak")
    func shelfOpenedByTheStreak() {
        let expected = [(6, 1), (7, 2), (13, 2), (14, 3), (29, 3), (30, 4), (59, 4), (60, 5), (99, 5), (100, 6)]
        for (days, shelves) in expected {
            var garden = Garden()
            garden.settle(Self.log(String(repeating: "T", count: days)), today: Self.day(days))
            #expect(garden.shelves == shelves, "after \(days) days in a row")
        }
    }

    @Test("Streak ends")
    func streakEnds() {
        var garden = Garden()
        Self.live("TTTTTTT", &garden)
        #expect(garden.shelves == 2)
        let missed = Self.live("TTTTTTTMR", &garden)
        let back = Self.live("TTTTTTTMRTT", &garden)
        #expect(missed == [])
        #expect(back == [.seedsPaid(1, reason: .day), .canFilled])
        #expect(garden.shelves == 2)
        #expect(garden.nextShelf == GardenShelf.Unlock(streak: 14, seeds: 25))
    }

    @Test("The sixth shelf")
    func theSixthShelf() {
        var garden = Garden()
        garden.settle(Self.log(String(repeating: "T", count: 99)), today: Self.day(99))
        #expect(garden.nextShelf == GardenShelf.Unlock(streak: 100, seeds: 85))
        let changes = garden.settle(Self.log(String(repeating: "T", count: 100)), today: Self.day(100))
        #expect(changes == [.seedsPaid(1, reason: .day), .canFilled, .shelfOpened(shelf: 6, by: .streak)])
        #expect(garden.nextShelf == nil)
    }

    @Test("All six shelves full")
    func allSixShelvesFull() {
        var garden = Garden()
        garden.settle(Self.log(String(repeating: "T", count: 105)), today: Self.day(105))
        #expect(garden.seeds == 155)
        #expect(garden.potCount == 30)
        for pot in 0..<30 { garden.plant(.daisy, in: pot) }
        #expect(garden.plants.count == 30)
        #expect(garden.seeds == 5)
        let past = garden.plant(.daisy, in: 30)
        #expect(past == [])
        let removed = garden.remove(0)
        #expect(removed == [.removed(pot: 0, kind: .daisy, wasDead: false)])
        let replanted = garden.plant(.daisy, in: 0)
        #expect(replanted == [.planted(pot: 0, kind: .daisy, price: 5)])
        #expect(garden.seeds == 0)
    }

    @Test("Locked shelf tapped: the sheet's offer")
    func lockedShelfTappedTheSheetsOffer() {
        var garden = Garden()
        garden.settle(Self.log("TTTTTMTTTTTMT"), today: Self.day(13))
        let offer = garden.shelfOffer(streak: 1)
        #expect(offer == ShelfOffer(shelf: 2, unlock: GardenShelf.Unlock(streak: 7, seeds: 15), daysLeft: 6, seeds: 16))
        #expect(offer?.missing == 0)
        let opened = garden.buyNextShelf()
        #expect(opened == [.shelfOpened(shelf: 2, by: .seeds(15))])
        #expect(garden.seeds == 1)
        #expect(garden.newShelf == nil)
        #expect(garden.shelfOffer(streak: 1) == ShelfOffer(shelf: 3, unlock: GardenShelf.Unlock(streak: 14, seeds: 25), daysLeft: 13, seeds: 1))
    }

    @Test("Not enough seeds for the shelf: the sheet's offer")
    func notEnoughSeedsForTheShelfTheSheetsOffer() {
        var garden = Garden()
        Self.live("TTT", &garden)
        let offer = garden.shelfOffer(streak: 3)
        #expect(offer == ShelfOffer(shelf: 2, unlock: GardenShelf.Unlock(streak: 7, seeds: 15), daysLeft: 4, seeds: 8))
        #expect(offer?.missing == 7)
    }

    @Test("The sheet never offers fewer than one day")
    func theSheetNeverOffersFewerThanOneDay() {
        var garden = Garden()
        Self.live("TTT", &garden)
        #expect([0, 6, 7, 9].map { garden.shelfOffer(streak: $0)?.daysLeft } == [7, 1, 1, 1])
    }

    @Test("No sheet once every shelf is open, or while the garden is frozen")
    func noSheetOnceEveryShelfIsOpenOrWhileFrozen() {
        var full = Garden()
        full.settle(Self.log(String(repeating: "T", count: 100)), today: Self.day(100))
        #expect(full.shelfOffer(streak: 100) == nil)
        var hidden = Garden()
        Self.live("TTT", &hidden)
        Self.hide(true, at: "TTT", &hidden)
        #expect(hidden.shelfOffer(streak: 3) == nil)
        var locked = Garden()
        Self.live("TTT", plus: false, &locked)
        #expect(locked.shelfOffer(streak: 3) == nil)
    }

    @Test("Each shelf costs its own price, in order")
    func eachShelfCostsItsOwnPriceInOrder() {
        var garden = Garden()
        garden.settle(Self.log(String(repeating: "TTTTTTM", count: 37)), today: Self.day(259))
        var offers: [String] = []
        while let offer = garden.shelfOffer(streak: 0) {
            offers.append("shelf \(offer.shelf) for \(offer.unlock.seeds)")
            garden.buyNextShelf()
        }
        #expect(offers == ["shelf 2 for 15", "shelf 3 for 25", "shelf 4 for 40", "shelf 5 for 60", "shelf 6 for 85"])
        #expect(garden.seeds == 2)
        #expect(garden.newShelf == nil)
    }

    @Test("Shelf opened by the streak is marked once")
    func shelfOpenedByTheStreakIsMarkedOnce() {
        var garden = Garden()
        Self.live("TTTTTT", &garden)
        #expect(garden.newShelf == nil)
        Self.live("TTTTTTT", &garden)
        #expect(garden.newShelf == 2)
        Self.live("TTTTTTTT", &garden)
        #expect(garden.newShelf == 2)
        garden.shelfSeen()
        #expect(garden.newShelf == nil)
        Self.live("TTTTTTTTT", &garden)
        #expect(garden.newShelf == nil)
        #expect(garden.shelves == 2)
    }

    @Test("Shelves open on the first visit are not marked")
    func shelvesOpenOnTheFirstVisitAreNotMarked() {
        var garden = Garden()
        garden.settle(Self.log(String(repeating: "T", count: 20)), today: Self.day(20))
        #expect(garden.shelves == 3)
        #expect(garden.newShelf == nil)
        Self.live(String(repeating: "T", count: 30), &garden)
        #expect(garden.shelves == 4)
        #expect(garden.newShelf == 4)
    }

    @Test("Streak ends: the shelves stay, the next needs a new streak or seeds")
    func streakEndsTheShelvesStay() {
        var garden = Garden()
        Self.live(Self.fortnight, &garden)
        #expect(garden.shelves == 3)
        #expect(garden.newShelf == 3)
        garden.shelfSeen()
        Self.live(Self.fortnight + "MRT", &garden)
        #expect(garden.shelves == 3)
        #expect(garden.newShelf == nil)
        #expect(garden.shelfOffer(streak: 1) == ShelfOffer(shelf: 4, unlock: GardenShelf.Unlock(streak: 30, seeds: 40), daysLeft: 29, seeds: 26))
        let bought = garden.buyNextShelf()
        #expect(bought == [])
        Self.live(Self.fortnight + "MR" + String(repeating: "T", count: 29), &garden)
        #expect(garden.shelves == 3)
        #expect(garden.newShelf == nil)
        Self.live(Self.fortnight + "MR" + String(repeating: "T", count: 30), &garden)
        #expect(garden.shelves == 4)
        #expect(garden.newShelf == 4)
    }

    @Test("A garden saved before the new-shelf mark")
    func aGardenSavedBeforeTheNewShelfMark() throws {
        let saved = Data("""
        {"balance":12,"plants":{},"today":20261209,"ledger":[],"coveredDays":[],"bestStreak":9,
         "shelvesBought":0,"watersItself":false,"isHidden":false,"isLocked":false}
        """.utf8)
        let garden = try JSONDecoder().decode(Garden.self, from: saved)
        #expect(garden.seeds == 12)
        #expect(garden.shelves == 2)
        #expect(garden.today == Self.day(9))
        #expect(garden.newShelf == nil)
    }

    // MARK: - Plants

    @Test("Living plant removed")
    func livingPlantRemoved() {
        var garden = Self.daisy(after: "T")
        let removed = garden.remove(0)
        #expect(removed == [.removed(pot: 0, kind: .daisy, wasDead: false)])
        #expect(garden.seeds == 1)
        #expect(garden.plants.isEmpty)
        let again = garden.remove(0)
        #expect(again == [])
    }

    @Test("Dead plant")
    func deadPlant() {
        var garden = Self.daisy(after: "T")
        Self.live("TMMMMR", &garden)
        let removed = garden.remove(0)
        #expect(removed == [.removed(pot: 0, kind: .daisy, wasDead: true)])
        #expect(garden.seeds == 1)
        #expect(garden.plants.isEmpty)
    }

    @Test("A grown plant")
    func aGrownPlant() {
        var garden = Self.daisy(after: "T")
        for pattern in ["TT", "TTT", "TTTT"] {
            Self.live(pattern, &garden)
            garden.pour(0)
        }
        #expect(garden.plants[0]?.stage == .grown)
        Self.live("TTTTT", &garden)
        let full = garden.pour(0)
        #expect(full == [.watered(pots: [0], by: .poured)])
        Self.live("TTTTTMR", &garden)
        #expect(garden.plants[0]?.condition == .thirsty)
        Self.live("TTTTTMRT", &garden)
        let thirsty = garden.pour(0)
        #expect(thirsty == [.watered(pots: [0], by: .poured), .recovered(plants: 1, by: .poured)])
        #expect(garden.plants[0]?.stage == .grown)
        #expect(garden.plants[0]?.condition == .fresh)
    }

    // MARK: - Settings, time away and access

    @Test("Waters itself")
    func watersItself() {
        var garden = Garden()
        Self.live("T", &garden)
        let turnedOn = garden.setWatersItself(true)
        #expect(turnedOn == [])
        garden.plant(.daisy, in: 0)
        let changes = Self.live("TT", &garden)
        #expect(changes == [
            .seedsPaid(1, reason: .day),
            .watered(pots: [0], by: .soakedIn),
            .grew(pot: 0, kind: .daisy, to: .sprout),
            .canFilled,
            .watered(pots: [0], by: .itself),
            .grew(pot: 0, kind: .daisy, to: .leaves),
        ])
        #expect(garden.water == .poured)
    }

    @Test("Garden hidden")
    func gardenHidden() {
        var garden = Self.daisy(after: "T")
        let hidden = Self.hide(true, at: "T", &garden)
        #expect(hidden == [])
        #expect(garden.plants[0]?.stage == .sprout)
        #expect(garden.water == .poured)
        let changes = Self.live("TMMMMMT", &garden)
        #expect(changes == [.seedsPaid(1, reason: .day)])
        #expect(garden.seeds == 2)
        #expect(garden.plants[0]?.stage == .sprout)
        #expect(garden.plants[0]?.condition == .fresh)
        #expect(garden.canOffer == nil)
        let poured = garden.pour(0)
        let planted = garden.plant(.daisy, in: 1)
        let removed = garden.remove(0)
        #expect(poured == [])
        #expect(planted == [])
        #expect(removed == [])
    }

    @Test("Garden turned back on")
    func gardenTurnedBackOn() {
        var garden = Self.daisy(after: "T")
        Self.hide(true, at: "T", &garden)
        Self.live("TMMMMMT", &garden)
        let shown = Self.hide(false, at: "TMMMMMT", &garden)
        #expect(shown == [.canFilled])
        #expect(garden.seeds == 2)
        let changes = Self.live("TMMMMMTT", &garden)
        #expect(changes == [.seedsPaid(1, reason: .day), .watered(pots: [0], by: .soakedIn), .grew(pot: 0, kind: .daisy, to: .leaves), .canFilled])
        #expect(garden.seeds == 3)
        #expect(garden.plants[0]?.condition == .fresh)
        let poured = garden.pour(0)
        #expect(poured == [.watered(pots: [0], by: .poured), .grew(pot: 0, kind: .daisy, to: .budding)])
    }

    @Test("Garden turned back on after three days on track: as it was left, three seeds saved")
    func gardenTurnedBackOnAfterThreeDaysOnTrack() {
        var garden = Self.daisy(after: "T")
        let left = garden.plants
        Self.hide(true, at: "T", &garden)
        #expect(garden.seedsWhenHidden == 1)
        Self.live("TTTT", &garden)
        let shown = Self.hide(false, at: "TTTT", &garden)
        #expect(shown == [.canFilled])
        #expect(garden.plants == left)
        #expect(garden.seeds == 4)
        #expect(garden.seedsWhenHidden == nil)
    }

    @Test("Hidden twice: the seeds are counted from the first time")
    func hiddenTwiceCountsFromTheFirstTime() {
        var garden = Self.daisy(after: "T")
        Self.hide(true, at: "T", &garden)
        Self.live("TT", &garden)
        Self.hide(true, at: "TT", &garden)
        #expect(garden.seedsWhenHidden == 1)
    }

    @Test("Garden hidden, then turned back on after four missed days")
    func gardenHiddenThenTurnedBackOnAfterFourMissedDays() {
        var garden = Self.daisy(after: Self.fortnight)
        Self.hide(true, at: Self.fortnight, &garden)
        let shown = Self.hide(false, at: Self.fortnight + "MMMMMR", &garden)
        #expect(shown == [])
        #expect(garden.isFrozen == false)
        #expect(garden.plants[0]?.condition == .fresh)
        let changes = Self.live(Self.fortnight + "MMMMMRT", &garden)
        #expect(changes == [.seedsPaid(1, reason: .day), .canFilled])
        #expect(garden.plants[0]?.condition == .fresh)
        #expect(garden.canOffer == nil)
    }

    @Test("No Pillie Plus")
    func noPilliePlus() {
        var garden = Self.daisy(after: "T")
        Self.live("TMMMMR", plus: false, &garden)
        #expect(garden.isFrozen)
        #expect(garden.plants[0]?.condition == .fresh)
        let changes = Self.live("TMMMMRMR", &garden)
        #expect(changes == [.dried(plants: 1, by: .missedDay)])
        #expect(garden.isFrozen == false)
        #expect(garden.plants[0]?.condition == .thirsty)
    }

    @Test("No Pillie Plus: it lapses while the app is closed")
    func noPilliePlusItLapsesWhileTheAppIsClosed() {
        var garden = Self.daisy(after: "T")
        Self.live("TT", &garden)
        garden.pour(0)
        #expect(garden.seeds == 2)
        #expect(garden.plants[0]?.stage == .leaves)
        let locked = garden.follow(Self.log("TTTMMMMR"), today: Self.day(8), hasPlus: false)
        #expect(locked == [.seedsPaid(1, reason: .day)])
        #expect(garden.isFrozen)
        let back = garden.follow(Self.log("TTTMMMMRT"), today: Self.day(9), hasPlus: true)
        #expect(back == [.seedsPaid(1, reason: .day), .canFilled])
        #expect(garden.isFrozen == false)
        #expect(garden.seeds == 4)
        #expect(garden.plants[0]?.stage == .leaves)
        #expect(garden.plants[0]?.condition == .fresh)
        #expect(garden.water == .full)
        #expect(garden.canOffer == nil)
    }

    @Test("No Pillie Plus: back with missed days behind it")
    func noPilliePlusBackWithMissedDaysBehindIt() {
        var garden = Self.daisy(after: Self.fortnight)
        let locked = garden.follow(Self.log(Self.fortnight + "MMMMMR"), today: Self.day(20), hasPlus: false)
        #expect(locked == [])
        let back = garden.follow(Self.log(Self.fortnight + "MMMMMR"), today: Self.day(20), hasPlus: true)
        #expect(back == [])
        #expect(garden.plants[0]?.condition == .fresh)
        let changes = Self.live(Self.fortnight + "MMMMMRT", &garden)
        #expect(changes == [.seedsPaid(1, reason: .day), .canFilled])
        #expect(garden.plants[0]?.condition == .fresh)
        #expect(garden.canOffer == nil)
    }

    @Test("No Pillie Plus for ten mixed days: the plants and the seeds it paid come back untouched")
    func noPilliePlusTenMixedDaysPlantsAndSeedsUntouched() {
        var garden = Garden()
        Self.live(Self.fortnight, &garden)
        garden.plant(.daisy, in: 0)
        garden.plant(.tomato, in: 1)
        Self.live(Self.fortnight + "TTTTTTTT", &garden)
        garden.pourAll()
        #expect(garden.plants[0]?.stage == .grown)
        #expect(garden.plants[1]?.stage == .grown)
        let grown = garden.plants
        let seedsBeforeLock = garden.seeds

        // Five on track, four missed, the tenth (today) never missed.
        let mixed = "TMTMTTMTMM"
        let pattern = Self.fortnight + "TTTTTTTT" + mixed
        Self.live(pattern, plus: false, &garden)
        #expect(garden.isFrozen)
        #expect(garden.plants == grown)
        #expect(garden.seeds == seedsBeforeLock + 5)

        let back = garden.follow(Self.log(pattern), today: Self.day(pattern.count), hasPlus: true)
        #expect(back == [])
        #expect(garden.isFrozen == false)
        #expect(garden.plants == grown)
        #expect(garden.seeds == seedsBeforeLock + 5)
        #expect(garden.canOffer == nil)
    }

    @Test("No Pillie Plus and hidden: Plus back, still frozen")
    func noPilliePlusAndHiddenPlusBackStillFrozen() {
        var garden = Self.daisy(after: "T")
        Self.hide(true, at: "T", &garden)
        Self.live("TMMMMR", plus: false, &garden)
        let back = garden.follow(Self.log("TMMMMRT"), today: Self.day(7), hasPlus: true)
        #expect(back == [.seedsPaid(1, reason: .day)])
        #expect(garden.isFrozen)
        #expect(garden.isLocked == false)
        #expect(garden.seeds == 2)
        #expect(garden.plants[0]?.condition == .fresh)
    }

    @Test("New phone or reinstall")
    func newPhoneOrReinstall() throws {
        var garden = Self.daisy(after: Self.fortnight)
        Self.live(Self.fortnight + "MMR", &garden)
        garden.buyCan()
        let saved = try JSONEncoder().encode(garden)
        #expect(try JSONDecoder().decode(Garden.self, from: saved) == garden)
    }

    @Test("Clock changes and travel")
    func clockChangesAndTravel() {
        var garden = Self.daisy(after: "T")
        Self.live("TTMTR", &garden)
        let before = garden
        let again = garden.settle(Self.log("TTMTR"), today: Self.day(5))
        #expect(again == [])
        #expect(garden == before)
    }

    @Test("Clock changes and travel: set back a day, then forward again")
    func clockChangesAndTravelSetBackADayThenForwardAgain() {
        var garden = Self.daisy(after: "T")
        Self.live("TTTMT", &garden)
        let before = garden
        #expect(garden.seeds == 4)
        #expect(garden.plants[0]?.condition == .thirsty)
        #expect(garden.water == .full)
        let back = garden.settle(Self.log("TTTM"), today: Self.day(4))
        #expect(back == [.recovered(plants: 1, by: .corrected)])
        let forward = garden.settle(Self.log("TTTMT"), today: Self.day(5))
        #expect(forward == [.dried(plants: 1, by: .corrected)])
        #expect(garden.seeds == 4)
        #expect(garden.water == .full)
        #expect(garden == before)
    }

    @Test("Pill logged from the notification while the app was closed")
    func pillLoggedFromTheNotificationWhileTheAppWasClosed() {
        var garden = Self.daisy(after: "T")
        Self.live("TR", &garden)
        #expect(garden.water == .empty)
        let changes = garden.settle(Self.log("TRTR"), today: Self.day(4))
        #expect(changes == [
            .seedsPaid(1, reason: .day),
            .canFilled,
            .watered(pots: [0], by: .soakedIn),
            .grew(pot: 0, kind: .daisy, to: .leaves),
        ])
        #expect(garden.seeds == 2)
        #expect(garden.water == .empty)
        #expect(garden.plants[0]?.stage == .leaves)
    }

    // MARK: - Debug states

    /// The garden a `pillie://debug/garden` link shows on December 28.
    private static func sample(_ query: String) throws -> Garden {
        let link = try #require(URL(string: "pillie://debug/garden?" + query))
        guard case .sample(let sample) = GardenDebugLink(link) else {
            Issue.record("not a sample: \(query)")
            return Garden()
        }
        return sample.garden(today: day(28))
    }

    private static func stages(_ garden: Garden) -> [GardenPlant.Stage] {
        garden.plants.keys.sorted().compactMap { garden.plants[$0]?.stage }
    }

    @Test("Debug link: the switch")
    func debugLinkTheSwitch() throws {
        let off = GardenDebugLink(try #require(URL(string: "pillie://debug/garden?switch=off&days=3")))
        let on = GardenDebugLink(try #require(URL(string: "pillie://debug/garden?switch=on&days=3")))
        let startOver = GardenDebugLink(try #require(URL(string: "pillie://debug/garden?switch=on&reset=1")))
        #expect(off == .off)
        #expect(on == .on(startOver: false))
        #expect(startOver == .on(startOver: true))
    }

    @Test("Debug state: a first visit")
    func debugStateAFirstVisit() throws {
        let garden = try Self.sample("days=0")
        #expect(garden.seeds == 5)
        #expect(garden.shelves == 1)
        #expect(garden.potCount == 5)
        #expect(garden.plants.isEmpty)
        #expect(garden.water == .empty)
        #expect(garden.today == Self.day(28))
    }

    @Test("Debug state: a streak of nine days")
    func debugStateAStreakOfNineDays() throws {
        let garden = try Self.sample("days=9")
        let bare = try Self.sample("")
        let spelled = try Self.sample("log=TTTTTTTTT")
        #expect(bare == garden)
        #expect(spelled == garden)
        #expect(garden.seeds == 2)
        #expect(garden.shelves == 2)
        #expect(Self.stages(garden) == [.grown, .grown, .leaves])
        #expect(garden.water == .full)
        let poured = try Self.sample("days=9&water=poured")
        #expect(Self.stages(poured) == [.grown, .grown, .budding])
        #expect(poured.water == .poured)
    }

    @Test("Debug state: two missed days in a row")
    func debugStateTwoMissedDaysInARow() throws {
        let garden = try Self.sample("days=12&missed=2")
        let spelled = try Self.sample("log=TTTTTTTTTTTTMMR")
        #expect(spelled == garden)
        #expect(garden.seeds == 0)
        #expect(garden.plants.count == 4)
        #expect(garden.plants.values.allSatisfy { $0.condition == .wilting })
        #expect(garden.water == .empty)
        #expect(garden.canOffer == CanOffer(days: [Self.day(26), Self.day(27)]))
    }

    @Test("Debug state: a break week")
    func debugStateABreakWeek() throws {
        let garden = try Self.sample("days=21&rest=7")
        #expect(garden.seeds == 0)
        #expect(garden.shelves == 3)
        #expect(garden.plants.count == 7)
        #expect(garden.plants.values.allSatisfy { $0.condition == .fresh })
        #expect(garden.water == .empty)
        #expect(garden.canOffer == nil)
    }

    @Test("Debug state: a break in the middle of missed days")
    func debugStateABreakInTheMiddleOfMissedDays() throws {
        let garden = try Self.sample("log=TTTTTTTTTTTTTTMMRRMR")
        #expect(garden.plants.count == 5)
        #expect(garden.plants.values.allSatisfy { $0.condition == .dried })
        #expect(garden.canOffer == CanOffer(days: [Self.day(23), Self.day(24), Self.day(27)]))
    }

    @Test("Debug state: the first day back, pill taken")
    func debugStateTheFirstDayBackPillTaken() throws {
        let garden = try Self.sample("log=TTTTTTTTTMMT")
        #expect(garden.seeds == 3)
        #expect(garden.water == .full)
        #expect(garden.plants.values.allSatisfy { $0.condition == .wilting })
        #expect(garden.canOffer == CanOffer(days: [Self.day(26), Self.day(27)]))
    }

    @Test("Debug state: a dead wall")
    func debugStateADeadWall() throws {
        let garden = try Self.sample("days=12&missed=4")
        #expect(garden.plants.count == 4)
        #expect(garden.plants.values.allSatisfy { $0.isDead })
        #expect(garden.canOffer == nil)
    }

    @Test("Debug state: forty seeds")
    func debugStateFortySeeds() throws {
        let garden = try Self.sample("seeds=40")
        #expect(garden.seeds == 40)
        #expect(garden.plants.count == 3)
    }

    @Test("Debug state: four shelves open")
    func debugStateFourShelvesOpen() throws {
        let garden = try Self.sample("shelves=4")
        #expect(garden.shelves == 4)
        #expect(garden.potCount == 20)
        #expect(garden.nextShelf == GardenShelf.Unlock(streak: 60, seeds: 60))
        let tooMany = try Self.sample("shelves=9")
        #expect(tooMany.shelves == 6)
    }

    @Test("Debug state: the shelf sheet")
    func debugStateTheShelfSheet() throws {
        let affordable = try Self.sample("days=3&seeds=16")
        #expect(affordable.shelfOffer(streak: 3) == ShelfOffer(shelf: 2, unlock: GardenShelf.Unlock(streak: 7, seeds: 15), daysLeft: 4, seeds: 16))
        let short = try Self.sample("days=3&seeds=3")
        #expect(short.shelfOffer(streak: 3)?.missing == 12)
        let pinned = try Self.sample("shelves=4&days=0&seeds=14")
        #expect(pinned.shelfOffer(streak: 0) == ShelfOffer(shelf: 5, unlock: GardenShelf.Unlock(streak: 60, seeds: 60), daysLeft: 60, seeds: 14))
        let sixth = try Self.sample("shelves=5&seeds=31")
        #expect(sixth.shelfOffer(streak: 9)?.unlock == GardenShelf.Unlock(streak: 100, seeds: 85))
    }

    @Test("Debug state: a new shelf, and set-up walls without the mark")
    func debugStateANewShelf() throws {
        #expect(try Self.sample("days=7").newShelf == 2)
        #expect(try Self.sample("days=7").shelves == 2)
        #expect(try Self.sample("days=6").newShelf == nil)
        #expect(try Self.sample("days=7&shelves=2").newShelf == nil)
        #expect(try Self.sample("days=7&planted=3").newShelf == nil)
        #expect(try Self.sample("full=1").newShelf == nil)
        #expect(try Self.sample("shelves=4&planted=10").newShelf == nil)
    }

    @Test("Debug state: a full wall of thirty")
    func debugStateAFullWallOfThirty() throws {
        let garden = try Self.sample("full=1")
        #expect(garden.shelves == 6)
        #expect(garden.plants.count == 30)
        #expect(garden.plants[0]?.kind == .daisy)
        #expect(garden.plants[1]?.kind == .tomato)
        #expect(Self.stages(garden).prefix(5) == [.planted, .sprout, .leaves, .budding, .grown])
        #expect(garden.plants.values.allSatisfy { $0.condition == .fresh })
        #expect(garden.water == .full)
    }

    @Test("Debug state: a half-planted wall of four shelves")
    func debugStateAHalfPlantedWall() throws {
        let garden = try Self.sample("shelves=4&planted=10")
        #expect(garden.shelves == 4)
        #expect(garden.plants.keys.sorted() == Array(0..<10))
        #expect(Self.stages(garden).prefix(5) == [.planted, .sprout, .leaves, .budding, .grown])
        #expect(garden.nextShelf == GardenShelf.Unlock(streak: 60, seeds: 60))
        #expect(garden.water == .full)
    }

    @Test("Debug state: waters itself")
    func debugStateWatersItself() throws {
        let garden = try Self.sample("itself=1")
        #expect(garden.watersItself)
        #expect(Self.stages(garden) == [.grown, .grown, .budding])
        #expect(garden.water == .poured)
    }

    @Test("Debug state: hidden")
    func debugStateHidden() throws {
        let garden = try Self.sample("hidden=1")
        #expect(garden.isHidden)
        #expect(garden.isFrozen)
        #expect(Self.stages(garden) == [.grown, .grown, .leaves])
        #expect(garden.seeds == 2)
    }

    @Test("Debug state: no Pillie Plus")
    func debugStateNoPilliePlus() throws {
        let garden = try Self.sample("plus=off")
        #expect(garden.isLocked)
        #expect(garden.isHidden == false)
        #expect(Self.stages(garden) == [.grown, .grown, .leaves])
        #expect(garden.seeds == 2)
    }

    @Test("The review ask's first seed: a living plant from a day before today")
    func reviewAskFirstSeed() {
        var garden = Garden()
        Self.live("TT", &garden)
        garden.plant(.daisy, in: 0)
        #expect(garden.hasLivingPlant(plantedBefore: Self.day(2)) == false)
        Self.live("TTT", &garden)
        #expect(garden.hasLivingPlant(plantedBefore: Self.day(3)))

        var dead = Self.daisy(after: Self.fortnight)
        Self.live(Self.fortnight + "MMMMR", &dead)
        #expect(dead.hasLivingPlant(plantedBefore: Self.day(19)) == false)
    }
}
#endif
