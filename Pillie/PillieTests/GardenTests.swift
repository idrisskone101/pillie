#if DEBUG
import Foundation
import Testing

@testable import Pillie

struct GardenTests {
    private static let calendar = Calendar(identifier: .gregorian)

    private static func stamp(_ day: Int) -> DayStamp {
        DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: day)) ?? .distantPast, calendar: calendar)
    }

    private static func day(_ day: Int, _ verdict: StreakVerdict, streak: Int = 1) -> GardenDay {
        GardenDay(day: stamp(day), verdict: verdict, streak: streak)
    }

    /// A garden with a daisy in pot 0, settled through day 1 with a full can.
    private static func planted() -> Garden {
        var garden = Garden()
        garden.settle([day(1, .counts)], today: stamp(1))
        garden.plant(.daisy, in: 0)
        return garden
    }

    @Test func aNewGardenHasOneShelfAndEnoughSeedsForADaisy() {
        let garden = Garden()
        #expect(garden.seeds == 5)
        #expect(garden.potCount == 4)
        #expect(garden.canAfford(.daisy))
        #expect(!garden.canAfford(.tomato))
        #expect(garden.water == .empty)
    }

    @Test func aDayOnTrackEarnsOneSeedAndFillsTheCan() {
        var garden = Garden()
        let earned = garden.settle([Self.day(1, .counts)], today: Self.stamp(1))
        #expect(earned == 1)
        #expect(garden.seeds == 6)
        #expect(garden.water == .full)
    }

    @Test func settlingTheSameDayTwiceEarnsOnce() {
        var garden = Garden()
        garden.settle([Self.day(1, .counts)], today: Self.stamp(1))
        let again = garden.settle([Self.day(1, .counts)], today: Self.stamp(1))
        #expect(again == 0)
        #expect(garden.seeds == 6)
    }

    @Test func everySeventhDayInARowEarnsFour() {
        var garden = Garden()
        let earned = garden.settle([Self.day(7, .counts, streak: 7)], today: Self.stamp(7))
        #expect(earned == 4)
    }

    @Test func todayStillOpenEarnsNothingAndSettlesLater() {
        var garden = Garden()
        let earned = garden.settle([Self.day(1, .neutral, streak: 0)], today: Self.stamp(1))
        #expect(earned == 0)
        let earnedAgain = garden.settle([Self.day(1, .counts)], today: Self.stamp(1))
        #expect(earnedAgain == 1)
    }

    @Test func undoingTodaysCheckInTakesTheSeedAndTheWaterBack() {
        var garden = Garden()
        garden.settle([Self.day(1, .counts)], today: Self.stamp(1))
        garden.settle([Self.day(1, .neutral, streak: 0)], today: Self.stamp(1))
        #expect(garden.seeds == 5)
        #expect(garden.water == .empty)
        let earned = garden.settle([Self.day(1, .counts)], today: Self.stamp(1))
        #expect(earned == 1)
    }

    @Test func plantingSpendsSeedsAndNeedsAnEmptyPot() {
        var garden = Garden()
        let planted = garden.plant(.daisy, in: 0)
        #expect(planted)
        #expect(garden.seeds == 0)
        #expect(garden.plants[0]?.stage == 0)
        let plantedAgain = garden.plant(.daisy, in: 1)
        #expect(!plantedAgain)
        #expect(!garden.canPlant(.daisy, in: 0))
        #expect(!garden.canPlant(.daisy, in: 4))
    }

    @Test func pouringGrowsAPlantOneStageOncePerCheckIn() {
        var garden = Self.planted()
        let watered = garden.water(0)
        #expect(watered)
        #expect(garden.plants[0]?.stage == 1)
        let wateredAgain = garden.water(0)
        #expect(!wateredAgain)
        #expect(garden.water == .poured)
    }

    @Test func waterNobodyPouredReachesThePlantsOvernight() {
        var garden = Self.planted()
        garden.settle([Self.day(2, .neutral, streak: 1)], today: Self.stamp(2))
        #expect(garden.plants[0]?.stage == 1)
        #expect(garden.water == .empty)
    }

    @Test func aMissedDayDriesEveryPlantOneStepAndEmptiesTheCan() {
        var garden = Self.planted()
        garden.water(0)
        garden.settle([Self.day(2, .missed, streak: 0), Self.day(3, .neutral, streak: 0)], today: Self.stamp(3))
        #expect(garden.plants[0]?.dryness == 1)
        #expect(garden.plants[0]?.stage == 1)
        #expect(garden.water == .empty)
    }

    @Test func waterLiftsDrynessBeforeItGrowsThePlant() {
        var garden = Self.planted()
        garden.water(0)
        garden.settle([Self.day(2, .missed, streak: 0), Self.day(3, .counts)], today: Self.stamp(3))
        garden.water(0)
        #expect(garden.plants[0]?.dryness == 0)
        #expect(garden.plants[0]?.stage == 1)
    }

    @Test func drynessStopsAtDried() {
        var garden = Self.planted()
        let missed = (2...6).map { Self.day($0, .missed, streak: 0) }
        garden.settle(missed + [Self.day(7, .neutral, streak: 0)], today: Self.stamp(7))
        #expect(garden.plants[0]?.dryness == 3)
    }

    @Test func aBreakDayChangesNothing() {
        var garden = Self.planted()
        garden.water(0)
        let before = garden.plants[0]
        garden.settle([Self.day(2, .neutral, streak: 1), Self.day(3, .neutral, streak: 1)], today: Self.stamp(3))
        #expect(garden.plants[0] == before)
        #expect(garden.seeds == 1)
    }

    @Test func aSevenDayStreakOpensTheSecondShelf() {
        var garden = Garden()
        garden.settle([Self.day(7, .counts, streak: 7)], today: Self.stamp(7))
        #expect(garden.shelves == 2)
        #expect(garden.nextShelf == GardenShelf.Unlock(streak: 14, seeds: 25))
    }

    @Test func aMissedDayNeverClosesAShelf() {
        var garden = Garden()
        garden.settle([Self.day(7, .counts, streak: 7)], today: Self.stamp(7))
        garden.settle([Self.day(8, .missed, streak: 0), Self.day(9, .counts)], today: Self.stamp(9))
        #expect(garden.shelves == 2)
    }

    @Test func seedsOpenTheNextShelfEarly() {
        var garden = Garden()
        let days = (1...10).map { Self.day($0, .counts, streak: $0 > 6 ? 1 : $0) }
        for day in days { garden.settle([day], today: day.day) }
        #expect(garden.seeds == 15)
        #expect(garden.shelves == 1)
        let bought = garden.buyNextShelf()
        #expect(bought)
        #expect(garden.seeds == 0)
        #expect(garden.shelves == 2)
        let boughtAgain = garden.buyNextShelf()
        #expect(!boughtAgain)
    }

    @Test func gardenDaysCountTheRunTheWayTheStreakDoes() {
        let walk = [
            (5, StreakVerdict.neutral), (4, .counts), (3, .counts), (2, .missed), (1, .counts),
        ].map { day, verdict in
            StreakWalkDay(
                date: Self.calendar.date(from: DateComponents(year: 2026, month: 12, day: day)) ?? .distantPast,
                verdict: verdict,
                isBeforeReset: false
            )
        }
        let days = GardenDay.days(from: walk, carried: 0, after: Self.stamp(1), today: Self.stamp(5), calendar: Self.calendar)
        #expect(days == [
            Self.day(2, .missed, streak: 0),
            Self.day(3, .counts, streak: 1),
            Self.day(4, .counts, streak: 2),
            Self.day(5, .neutral, streak: 2),
        ])
    }

    @Test func aNewGardenOnlySeesTodayButKeepsTheRunBehindIt() {
        let walk = [(3, StreakVerdict.counts), (2, .counts), (1, .counts)].map { day, verdict in
            StreakWalkDay(
                date: Self.calendar.date(from: DateComponents(year: 2026, month: 12, day: day)) ?? .distantPast,
                verdict: verdict,
                isBeforeReset: false
            )
        }
        let days = GardenDay.days(from: walk, carried: 4, after: nil, today: Self.stamp(3), calendar: Self.calendar)
        #expect(days == [Self.day(3, .counts, streak: 7)])
    }

    @Test func aSavedGardenComesBackTheSame() throws {
        var garden = Self.planted()
        garden.water(0)
        let saved = try JSONEncoder().encode(garden)
        #expect(try JSONDecoder().decode(Garden.self, from: saved) == garden)
    }
}
#endif
