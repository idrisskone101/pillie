#if DEBUG
import Foundation

extension Garden {
    /// A garden grown by the real rules: `days` on track with everything planted and watered as
    /// seeds allow, then `missed` days missed. With no missed days the last check-in is today's,
    /// and `poured` says whether its water has gone on the plants yet.
    static func sample(days: Int, missed: Int = 0, poured: Bool = false, today: DayStamp) -> Garden {
        var garden = Garden()
        let firstDay = today.advanced(by: missed > 0 ? -(days + missed) : 1 - days)
        for index in 0..<days {
            let day = firstDay.advanced(by: index)
            garden.settle([GardenDay(day: day, verdict: .counts, streak: index + 1)], today: day)
            let wanted: PlantSpecies = index % 3 == 1 ? .tomato : .daisy
            if let pot = (0..<garden.potCount).first(where: { garden.plants[$0] == nil }) {
                if !garden.plant(wanted, in: pot) { garden.plant(.daisy, in: pot) }
            }
            guard index < days - 1 || poured || missed > 0 else { continue }
            for pot in garden.plants.keys { garden.water(pot) }
        }
        guard missed > 0 else { return garden }
        let missedDays = (0..<missed).map {
            GardenDay(day: today.advanced(by: $0 - missed), verdict: .missed, streak: 0)
        }
        garden.settle(missedDays + [GardenDay(day: today, verdict: .neutral, streak: 0)], today: today)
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
