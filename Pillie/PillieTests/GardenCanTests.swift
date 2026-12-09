#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// Buying a watering can (ENG-293): the hint row's offer and what the sheet says, for each debug
/// link the board's cases are checked against, and the sheet worked out from a real streak walk.
/// Value types only, so `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenCanTests {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let today = DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9)) ?? .distantPast, calendar: calendar)

    private static func garden(_ query: String) throws -> Garden {
        let url = try #require(URL(string: "pillie://debug/garden?" + query))
        guard case .sample(let sample) = GardenDebugLink(url) else {
            Issue.record("not a sample: \(query)")
            return Garden()
        }
        return sample.garden(today: today)
    }

    /// The sheet for a link's offer, with the streak now and with every offered day covered.
    private static func pitch(_ query: String, now: Int, ifCovered: Int, pillToTake: Bool = true) throws -> GardenCanPitch {
        let garden = try garden(query)
        let offer = try #require(garden.canOffer)
        return GardenCanPitch(offer: offer, seeds: garden.seeds, streakNow: now, streakIfCovered: ifCovered, hasPillToTake: pillToTake)
    }

    // MARK: - The hint row

    @Test("One missed day: Buy a can in the hint row")
    func oneMissedDayHint() throws {
        let hint = GardenHint(try Self.garden("days=12&missed=1&seeds=13"), rest: nil)
        #expect(hint == .onSale(.trouble(.dry(.thirsty, missedDays: 1), hasCan: true), missedDays: 1))
        #expect(hint.action == .buyCan)
        #expect(hint.action?.key == "garden.action.buy_can")
        #expect(hint.actionSetAside == nil)
    }

    @Test("Three missed days: the row still says one more and they die")
    func threeMissedDaysHint() throws {
        let hint = GardenHint(try Self.garden("days=12&missed=3&seeds=13"), rest: nil)
        #expect(hint.hintKey == "garden.hint.one_more")
    }

    @Test("Dead plants beside an offer: the row keeps the dead wall's words")
    func deadPlantsBesideAnOffer() {
        let hint = GardenHint.onSale(.trouble(.dead(plants: 4), hasCan: true), missedDays: 1)
        #expect(hint.hintKey == "garden.hint.cut_at_soil")
        #expect(hint.statusKey == "garden.status.no_water_helps")
        #expect(hint.isWarning)
    }

    @Test("Four missed days: a dead wall and nothing to buy")
    func fourMissedDays() throws {
        let garden = try Self.garden("days=12&missed=4&seeds=13")
        #expect(garden.canOffer == nil)
        #expect(GardenHint(garden, rest: nil) == .trouble(.dead(plants: 4), hasCan: true))
    }

    @Test("Pill taken first after missed days: Buy a can replaces Water all, which VoiceOver keeps")
    func pillTakenFirst() throws {
        let hint = GardenHint(try Self.garden("log=TTTTTTTTTMMT"), rest: nil)
        #expect(hint == .onSale(.canFull(worn: nil), missedDays: 2))
        #expect(hint.statusKey == "garden.status.can_full")
        #expect(hint.hintKey == "garden.hint.missed_days")
        #expect(hint.can == .full)
        #expect(hint.isWarning == false)
        #expect(hint.action == .buyCan)
        #expect(hint.actionSetAside == .waterAll)
        let nextDay = GardenHint(try Self.garden("log=TTTTTTTTTMMTT"), rest: nil)
        #expect(nextDay == .canFull(worn: nil))
        #expect(nextDay.action == .waterAll)
    }

    @Test("The can lifted or rain falling: the offer waits")
    func liftedOrRaining() throws {
        let garden = try Self.garden("log=TTTTTTTTTMMT")
        #expect(GardenHint(garden, rest: nil, canIsLifted: true) == .holdOverPlant)
        #expect(GardenHint(garden, rest: nil, rainShelf: 0) == .raining(shelf: 2, of: 2))
    }

    @Test("No missed day: nothing to buy")
    func noMissedDay() throws {
        let hint = GardenHint(try Self.garden("days=9&seeds=40"), rest: nil)
        #expect(hint == .canFull(worn: nil))
        #expect(hint.action == .waterAll)
    }

    @Test("Waters itself: no can in the tray, and the offer sits in the hint row")
    func watersItself() throws {
        let hint = GardenHint(try Self.garden("days=12&missed=1&itself=1&seeds=13"), rest: nil)
        #expect(hint == .onSale(.trouble(.dry(.thirsty, missedDays: 1), hasCan: false), missedDays: 1))
        #expect(hint.can == nil)
        #expect(hint.action == .buyCan)
    }

    @Test("After buying: fresh plants, the can empty, and what was missed is covered")
    func afterBuying() throws {
        let garden = try Self.garden("days=12&missed=1&cans=1&seeds=3")
        #expect(garden.seeds == 3)
        #expect(garden.plants[0]?.condition == .fresh)
        let hint = GardenHint(garden, rest: nil)
        #expect(hint == .covered(hasCan: true))
        #expect(hint.statusKey == "garden.status.watered")
        #expect(hint.hintKey == "garden.hint.covered")
        #expect(hint.can == .empty)
        #expect(hint.action == nil)
        #expect(GardenHint(try Self.garden("days=12&missed=1&cans=1&itself=1"), rest: nil).can == nil)
    }

    @Test("Every can bought, plants still dry from an earlier run: the row stays on the dry plants")
    func coveredButStillDry() throws {
        var garden = try Self.garden("log=TTTTTTTTTMMMTMR&seeds=40")
        #expect(garden.buyCans(1).isEmpty == false)
        #expect(garden.canOffer == nil)
        #expect(garden.isRunCovered)
        #expect(garden.plants[0]?.condition == .wilting)
        #expect(GardenHint(garden, rest: nil) == .trouble(.dry(.wilting, missedDays: 0), hasCan: true))
    }

    // MARK: - The sheet

    @Test("One missed day: the sheet names the streak the can keeps")
    func oneMissedDaySheet() throws {
        let fresh = try Self.pitch("days=12&missed=1&seeds=13", now: 0, ifCovered: 34)
        #expect(fresh == GardenCanPitch(body: .keepsOne(streak: 34), primary: .buyOne, secondary: nil))
        #expect(fresh.titleKey == "garden.can.sheet.title")
        #expect(fresh.dismissKey == "global.action.not_now")
        let ended = try Self.pitch("days=12&missed=1&seeds=13", now: 0, ifCovered: 0)
        #expect(ended == GardenCanPitch(body: .streakEnded, primary: .buyOne, secondary: nil))
    }

    @Test("Pill taken first: the streak counts today, and the can keeps one more")
    func pillTakenFirstSheet() throws {
        let pitch = try Self.pitch("log=TTTTTTTTTMT&seeds=13", now: 1, ifCovered: 35, pillToTake: false)
        #expect(pitch == GardenCanPitch(body: .keepsOne(streak: 35), primary: .buyOne, secondary: nil))
    }

    @Test("Two missed days: two cans for 20 keep the streak, or one can for 10")
    func twoMissedDaysSheet() throws {
        let pitch = try Self.pitch("days=12&missed=2&seeds=22", now: 0, ifCovered: 12)
        #expect(pitch == GardenCanPitch(body: .keepsTwo(streak: 12), primary: .buy(cans: 2), secondary: .buy(cans: 1)))
        #expect(pitch.primary.cans == 2)
        #expect(pitch.secondary?.cans == 1)
        let ended = try Self.pitch("days=12&missed=2&seeds=22", now: 0, ifCovered: 0)
        #expect(ended == GardenCanPitch(body: .streakEnded, primary: .buyOne, secondary: nil))
    }

    @Test("Two missed days with seeds for one can: one can is the button, two say what is missing")
    func twoMissedDaysSeedsForOne() throws {
        let pitch = try Self.pitch("days=12&missed=2&seeds=13", now: 0, ifCovered: 20)
        #expect(pitch == GardenCanPitch(body: .keepsTwo(streak: 20), primary: .buy(cans: 1), secondary: .short(missing: 7)))
        #expect(pitch.secondary?.cans == nil)
    }

    @Test("Three missed days: the streak has ended, and a can is the plants' last day")
    func threeMissedDaysSheet() throws {
        #expect(try Self.pitch("days=12&missed=3&seeds=13", now: 0, ifCovered: 0) == GardenCanPitch(body: .lastDay, primary: .buyOne, secondary: nil))
        #expect(try Self.pitch("days=12&missed=3&cans=1&seeds=13", now: 0, ifCovered: 0) == GardenCanPitch(body: .streakEnded, primary: .buyOne, secondary: nil))
    }

    @Test("Not enough seeds: the button says how many are missing, and today's pill is the free way")
    func notEnoughSeeds() throws {
        let pitch = try Self.pitch("days=12&missed=2&seeds=6", now: 0, ifCovered: 12)
        #expect(pitch == GardenCanPitch(body: .short(seeds: 6, freeWay: true), primary: .short(missing: 4), secondary: nil))
        #expect(pitch.titleKey == "garden.can.sheet.title.short")
        #expect(pitch.dismissKey == "global.action.close")
        let noPill = try Self.pitch("log=TTTTTTTTTMMRR&break=2&seeds=6", now: 0, ifCovered: 9, pillToTake: false)
        #expect(noPill == GardenCanPitch(body: .short(seeds: 6, freeWay: false), primary: .short(missing: 4), secondary: nil))
    }

    // MARK: - The sheet from a real streak walk

    /// Lives `log` as the app does, one letter a day, today last: T taken, M missed, U unrecorded
    /// (before Pillie tracked the pack), R nothing to take. The garden opens on day `opened`,
    /// counted from 0, and from then settles once a day from the bridged walk. Returns the sheet
    /// the screen would show today with 40 seeds.
    private static func livedPitch(_ log: String, opened: Int) throws -> GardenCanPitch {
        let first = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 1)))
        let dates = log.indices.map { calendar.date(byAdding: .day, value: log.distance(from: log.startIndex, to: $0), to: first) ?? first }
        let verdicts: [StreakVerdict] = log.map { letter in
            switch letter {
            case "T": .counts
            case "M": .missed
            case "U": .unrecorded
            default: .neutral
            }
        }
        func walk(through end: Int, covered: Set<DayStamp>) -> some Sequence<StreakWalkDay> {
            let days = (0...end).reversed().map { StreakWalkDay(date: dates[$0], verdict: verdicts[$0], isBeforeReset: false) }
            return StreakWalk.bridged(days, covered: covered, calendar: calendar)
        }
        var garden = Garden()
        for end in opened..<log.count {
            let today = DayStamp(dates[end], calendar: calendar)
            let days = GardenDay.days(
                from: walk(through: end, covered: garden.coveredDays),
                carried: 0,
                after: garden.firstDay.map { $0.advanced(by: -1, calendar: calendar) },
                today: today,
                calendar: calendar
            )
            garden.follow(days, today: today, hasPlus: true)
        }
        garden.debugSet(seeds: 40)
        let offer = try #require(garden.canOffer)
        let last = log.count - 1
        return GardenCanPitch(
            offer: offer,
            seeds: garden.seeds,
            streakNow: StreakWalk.streak(of: walk(through: last, covered: garden.coveredDays), carried: 0),
            streakIfCovered: StreakWalk.streak(of: walk(through: last, covered: garden.coveredDays.union(offer.days)), carried: 0),
            hasPillToTake: true
        )
    }

    @Test("A missed day before the garden opened: the can saves the plants, the streak has ended")
    func missedBeforeTheGardenOpened() throws {
        #expect(try Self.livedPitch("TTTTTMMR", opened: 6) == GardenCanPitch(body: .streakEnded, primary: .buyOne, secondary: nil))
    }

    @Test("Three missed days, two of them in the garden: two cans do not keep the streak")
    func threeMissedTwoInTheGarden() throws {
        #expect(try Self.livedPitch("TTTTMMMR", opened: 5) == GardenCanPitch(body: .streakEnded, primary: .buyOne, secondary: nil))
    }

    @Test("A day before tracking began after a missed day: the streak has ended")
    func unrecordedDayInTheRun() throws {
        #expect(try Self.livedPitch("TTTTTMUR", opened: 5) == GardenCanPitch(body: .streakEnded, primary: .buyOne, secondary: nil))
    }

    @Test("Missed days the garden saw whole: one can keeps five days, two cans keep five")
    func missedDaysTheGardenSawWhole() throws {
        #expect(try Self.livedPitch("TTTTTMR", opened: 0) == GardenCanPitch(body: .keepsOne(streak: 5), primary: .buyOne, secondary: nil))
        #expect(try Self.livedPitch("TTTTTMMR", opened: 0) == GardenCanPitch(body: .keepsTwo(streak: 5), primary: .buy(cans: 2), secondary: .buy(cans: 1)))
        #expect(try Self.livedPitch("TTTTTMMMR", opened: 0) == GardenCanPitch(body: .lastDay, primary: .buyOne, secondary: nil))
    }

    @Test("Pill taken first after a missed day: the can keeps the run with today in it")
    func livedPillTakenFirst() throws {
        #expect(try Self.livedPitch("TTTTTMT", opened: 0) == GardenCanPitch(body: .keepsOne(streak: 6), primary: .buyOne, secondary: nil))
    }
}
#endif
