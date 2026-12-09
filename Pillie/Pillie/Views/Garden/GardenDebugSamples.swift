#if DEBUG
import Foundation

extension Garden {
    /// A garden grown by the real rules: `days` on track with everything planted and watered as
    /// seeds allow, then `missed` days missed. With no missed days the last check-in is today's,
    /// and `poured` says whether its water has gone on the plants yet.
    ///
    /// With `back` set, the first day after the missed run buys `cans` cans before `back - 1`
    /// more days on track lead up to today, open. Planting during the lead-in holds back
    /// `cans * Garden.canPrice` seeds, so the cans are still affordable once the run ends.
    static func sample(days: Int, missed: Int = 0, poured: Bool = false, cans: Int = 0, back: Int = 0, today: DayStamp) -> Garden {
        var garden = Garden()
        let reserve = cans * Garden.canPrice
        let firstDay = today.advanced(by: missed > 0 ? -(days + missed + back) : 1 - days)
        for index in 0..<days {
            let day = firstDay.advanced(by: index)
            garden.settle([GardenDay(day: day, kind: .onTrack, streak: index + 1)], today: day)
            let wanted: PlantKind = index % 3 == 1 ? .tomato : .daisy
            if let pot = (0..<garden.potCount).first(where: { garden.plants[$0] == nil }) {
                if garden.seeds - reserve >= wanted.row.price {
                    garden.plant(wanted, in: pot)
                } else if garden.seeds - reserve >= PlantKind.daisy.row.price {
                    garden.plant(.daisy, in: pot)
                }
            }
            guard index < days - 1 || poured || missed > 0 else { continue }
            garden.pourAll()
        }
        guard missed > 0 else { return garden }
        let missedDays = (0..<missed).map {
            GardenDay(day: today.advanced(by: $0 - missed - back), kind: .missed, streak: 0)
        }
        guard back > 0 else {
            garden.settle(missedDays + [GardenDay(day: today, kind: .rest, streak: 0)], today: today)
            return garden
        }
        garden.settle(missedDays, today: today.advanced(by: -back))
        for index in 0..<back {
            let day = today.advanced(by: index - back)
            garden.settle([GardenDay(day: day, kind: .onTrack, streak: index + 1)], today: day)
            if index == 0 {
                for _ in 0..<cans { garden.buyCan() }
            }
        }
        garden.settle([GardenDay(day: today, kind: .rest, streak: 0)], today: today)
        return garden
    }
}

extension Garden {
    /// The sample a debug link asked for. The tabs take it when they hear `pillieDebugGarden`,
    /// or when they are built if the link also turned the garden on.
    @MainActor static var pendingSample: Garden?
}

extension Notification.Name {
    /// `Garden.pendingSample` is waiting. The tabs show it and stop following the streak.
    static let pillieDebugGarden = Notification.Name("pillieDebugGarden")
}
#endif
