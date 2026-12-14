#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// The row under the week on the pill taken screen (ENG-298, board section 2), forecast from each
/// debug link the way `GardenStore.pillRow` forecasts a sample: today settled on track on a copy.
/// Value types only, so `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenPillRowTests {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let today = DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9)) ?? .distantPast, calendar: calendar)

    private static func sample(_ query: String) throws -> GardenDebugSample {
        let url = try #require(URL(string: "pillie://debug/garden?" + query))
        guard case .sample(let sample) = GardenDebugLink(url) else {
            Issue.record("not a sample: \(query)")
            return GardenDebugSample { _ in nil }
        }
        return sample
    }

    /// The row today's pill would bring on the link's garden.
    private static func row(_ query: String) throws -> GardenPillRow? {
        let sample = try sample(query)
        let today = GardenDay(day: today, kind: .onTrack, streak: sample.streakTakingToday)
        return sample.garden(today: Self.today).pillRow(settling: [today], today: Self.today)
    }

    @Test("A garden that has not settled today shows no row: older days would be credited to this pill")
    func behindGarden() throws {
        let sample = try Self.sample("days=9&rest=1")
        let yesterday = Self.today.advanced(by: -1, calendar: Self.calendar)
        let days = [
            GardenDay(day: Self.today, kind: .onTrack, streak: 10),
            GardenDay(day: Self.today.advanced(by: 1, calendar: Self.calendar), kind: .rest, streak: 10),
        ]
        let tomorrow = days[1].day
        #expect(sample.garden(today: Self.today).pillRow(settling: days, today: tomorrow) == nil)
        #expect(Garden().pillRow(settling: [days[0]], today: Self.today) == nil)
        #expect(sample.garden(today: yesterday).pillRow(settling: [days[0]], today: Self.today) == nil)
    }

    @Test("An ordinary day: one seed, and the can is full")
    func ordinaryDay() throws {
        let row = try #require(try Self.row("days=9&rest=1"))
        #expect(row.seeds == .one)
        #expect(row.news == .canFull)
        #expect(row.titleKey == "garden.pill.seeds.one")
        #expect(row.subtitleKey == "garden.pill.can_full")
    }

    @Test("Every seventh day: four seeds, a week in a row")
    func seventhDay() throws {
        #expect(try Self.sample("days=20&rest=1").streakTakingToday == 21)
        let row = try #require(try Self.row("days=20&rest=1"))
        #expect(row.seeds == .four)
        #expect(row.news == .weekInARow)
        #expect(row.titleKey == "garden.pill.seeds.four")
        #expect(row.subtitleKey == "garden.pill.week")
    }

    @Test("The seventh day opens shelf 2: the row says so")
    func shelfOpened() throws {
        let row = try #require(try Self.row("log=TTTTTTR"))
        #expect(row.seeds == .four)
        #expect(row.news == .shelfOpened)
        #expect(row.subtitleKey == "garden.pill.shelf")
    }

    @Test("The first pill back after one to three missed days: cans are on sale today")
    func firstPillBack() throws {
        for missed in 1...3 {
            let row = try #require(try Self.row("days=12&missed=\(missed)"))
            #expect(row.seeds == .one)
            #expect(row.news == .canOnSale)
            #expect(row.subtitleKey == "garden.pill.can_on_sale")
        }
    }

    @Test("The first pill back after four missed days: the wall is dead, so the row points at planting")
    func afterADeadWall() throws {
        let row = try #require(try Self.row("days=12&missed=4"))
        #expect(row.news == .nothingPlanted(seeds: 1, price: 5))
    }

    @Test("A garden that waters itself: the pill watered it")
    func watersItself() throws {
        let row = try #require(try Self.row("days=9&rest=1&itself=1"))
        #expect(row.news == .watered)
        #expect(row.subtitleKey == "garden.pill.watered")
    }

    @Test("Nothing planted on a first visit: six seeds after the pill, and a daisy costs five")
    func nothingPlanted() throws {
        let row = try #require(try Self.row("days=0"))
        #expect(row.seeds == .one)
        #expect(row.news == .nothingPlanted(seeds: 6, price: 5))
        #expect(row.subtitleKey == "garden.pill.plant")
    }

    @Test("A day back after missed days, with no can bought: the can is full and the plants are thirsty")
    func thirsty() throws {
        let row = try #require(try Self.row("log=TTTTTTTTTTMMTR"))
        #expect(row.seeds == .one)
        #expect(row.news == .thirsty)
        #expect(row.subtitleKey == "garden.pill.thirsty")
    }

    @Test("Missed days all covered by cans: the cans lifted the plants, so the can is simply full")
    func coveredByCans() throws {
        let row = try #require(try Self.row("days=12&missed=2&cans=2"))
        #expect(row.news == .canFull)
    }

    @Test("A frozen garden, hidden or without Plus, has no row")
    func frozen() throws {
        #expect(try Self.row("days=9&rest=1&hidden=1") == nil)
        #expect(try Self.row("days=9&rest=1&plus=off") == nil)
    }

    @Test("A day with nothing to take pays no seed, so there is no row")
    func restDay() throws {
        let garden = try Self.sample("days=9&rest=1").garden(today: Self.today)
        #expect(garden.pillRow(settling: [GardenDay(day: Self.today, kind: .rest, streak: 9)], today: Self.today) == nil)
    }

    @Test("Today already settled on track: nothing new to say")
    func alreadyOnTrack() throws {
        #expect(try Self.row("days=9") == nil)
    }

    @Test("A seed paid only because a past day was corrected makes no row")
    func correctedDay() throws {
        let garden = try Self.sample("log=TTMT").garden(today: Self.today)
        let days = [
            GardenDay(day: Self.today.advanced(by: -1, calendar: Self.calendar), kind: .onTrack, streak: 3),
            GardenDay(day: Self.today, kind: .onTrack, streak: 4),
        ]
        #expect(garden.pillRow(settling: days, today: Self.today) == nil)
    }
}
#endif
