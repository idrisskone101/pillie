import Foundation
import Observation
import os

/// The saved garden. Views read `garden` and change it through here, so every change is kept.
@MainActor
@Observable
final class GardenStore {
    private(set) var garden: Garden
    /// The Garden pane is on screen. Panes stay alive off screen, so the scene's clock needs telling.
    /// Leaving the pane means the new shelf has been seen.
    var isShowing = false {
        didSet { if oldValue, !isShowing { shelfSeen() } }
    }
    /// "The garden dried out" shows once, the first time the pane shows a dead plant. Kept beside
    /// the garden, not in it, so saved gardens still decode.
    private(set) var hasSeenDriedOutNote: Bool
    #if DEBUG
    /// The debug sample on show. It does not follow the pill log.
    private(set) var sample: GardenDebugSample?
    /// A pot action a debug link asked for. The Garden screen takes it and sets it back to nil.
    var debugAction: GardenPotActionLink?
    #endif
    /// Where planting starts on a debug sample. The Garden screen takes it and sets it back to nil.
    /// Only a Debug build's link sets it.
    var debugPlanting: GardenPlanting?
    /// Seeds earned while the garden was hidden, for the line the Garden screen shows the next time
    /// it is on screen after being shown again. The screen takes it and sets it back to nil.
    var seedsSavedToast: Int?

    /// What the tab shows. The one place this is worked out for the app.
    var access: GardenAccess {
        GardenAccess(garden: garden)
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let telemetry: ProductAnalyticsTelemetry
    @ObservationIgnored private var report: GardenReport

    private static let storageKey = "garden.v2"
    private static let driedOutNoteKey = "garden.driedOutNoteSeen"
    private static let reportKey = "garden.report.v1"
    #if DEBUG
    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "garden")
    #endif

    init(defaults: UserDefaults = .standard, telemetry: ProductAnalyticsTelemetry = .live) {
        self.defaults = defaults
        self.telemetry = telemetry
        // SwiftUI can build a store more than once for one screen, so `launchPerson` reports a
        // garden that does not read, once per launch.
        let garden = (try? Self.savedGarden(defaults: defaults)) ?? Garden()
        self.garden = garden
        hasSeenDriedOutNote = defaults.bool(forKey: Self.driedOutNoteKey)
        report = Self.savedReport(defaults: defaults) ?? GardenReport(baseline: garden)
    }

    /// The garden's person properties for `app_launched`. Nil with the switch off. Reports a saved
    /// garden that does not read, which is the one place that runs once a launch.
    static func launchPerson(defaults: UserDefaults = .standard, telemetry: ProductAnalyticsTelemetry = .live) -> GardenPersonState? {
        guard GardenSwitch.isOn else { return nil }
        let garden: Garden
        do {
            garden = try savedGarden(defaults: defaults) ?? Garden()
        } catch {
            telemetry.trackError(.garden, error: error, context: ["operation": "read"])
            garden = Garden()
        }
        return (savedReport(defaults: defaults) ?? GardenReport(baseline: garden)).person(of: garden)
    }

    var owesDriedOutNote: Bool {
        isShowing && !hasSeenDriedOutNote && !garden.isFrozen && garden.plants.values.contains(where: \.isDead)
    }

    /// Set as the note is shown, so a note closed by quitting the app still counts as seen.
    func markDriedOutNoteSeen() {
        setDriedOutNoteSeen(true)
    }

    private func setDriedOutNoteSeen(_ seen: Bool) {
        hasSeenDriedOutNote = seen
        defaults.set(seen, forKey: Self.driedOutNoteKey)
    }

    private var followsStreak: Bool {
        #if DEBUG
        sample == nil
        #else
        true
        #endif
    }

    /// Missed days a bought watering can covered, read the same way `init` reads the whole
    /// garden, so `PillStore.init` agrees with it at launch.
    static func savedCoveredDays(defaults: UserDefaults = .standard) -> Set<DayStamp> {
        (try? savedGarden(defaults: defaults))?.coveredDays ?? []
    }

    /// The saved garden's living plants, for the notifications, which plan without the store.
    static func savedGrowingPlants(defaults: UserDefaults = .standard) -> GrowingPlants? {
        guard GardenSwitch.isOn else { return nil }
        return (try? savedGarden(defaults: defaults)).flatMap { GrowingPlants(garden: $0) }
    }

    /// Whether the saved garden has a living plant from before `day`, for the review ask, which
    /// runs above the tabs that own the store.
    static func savedGardenHasLivingPlant(plantedBefore day: DayStamp, defaults: UserDefaults = .standard) -> Bool {
        guard GardenSwitch.isOn else { return false }
        return (try? savedGarden(defaults: defaults))?.hasLivingPlant(plantedBefore: day) ?? false
    }

    /// Throws when a saved garden does not decode. Nil when none was saved.
    private static func savedGarden(defaults: UserDefaults) throws -> Garden? {
        try defaults.data(forKey: storageKey).map { try JSONDecoder().decode(Garden.self, from: $0) }
    }

    /// A report that does not decode is taken again as a baseline, so nothing old reads as new.
    private static func savedReport(defaults: UserDefaults) -> GardenReport? {
        defaults.data(forKey: reportKey).flatMap { try? JSONDecoder().decode(GardenReport.self, from: $0) }
    }

    /// Works the garden out again from every day it has seen, so a day fixed in History reaches it.
    @discardableResult
    func settle(from store: PillStore, hasPlus: Bool) -> [GardenChange] {
        guard followsStreak else { return [] }
        #if DEBUG
        let start = ContinuousClock.now
        #endif
        let (days, today) = gardenDays(from: store)
        let changes = change(.changed) { $0.follow(days, today: today, hasPlus: hasPlus) }
        #if DEBUG
        let milliseconds = (ContinuousClock.now - start) / .milliseconds(1)
        Self.logger.notice("garden settle: \(days.count) days, \(milliseconds, format: .fixed(precision: 1)) ms, \(changes.count) changes")
        #endif
        return changes
    }

    @discardableResult
    func plant(_ kind: PlantKind, in pot: Int) -> Bool {
        !change(.changed) { $0.plant(kind, in: pot) }.isEmpty
    }

    /// Pours on the pots that can take it, and answers each plant that drank, as it now stands.
    func water(_ pots: [Int], by pour: GardenPour) -> [Int: GardenPlant] {
        let drinking = pots.filter(garden.canWater)
        guard !drinking.isEmpty else { return [:] }
        change(.poured(pour)) { garden in
            drinking.flatMap { garden.pour($0) }
        }
        return drinking.reduce(into: [:]) { plants, pot in plants[pot] = garden.plants[pot] }
    }

    /// One purchase, saved once however many cans it holds.
    func buyCans(_ count: Int) -> [GardenChange] {
        change(.changed) { $0.buyCans(count) }
    }

    @discardableResult
    func buyNextShelf() -> Bool {
        !change(.changed) { $0.buyNextShelf() }.isEmpty
    }

    private func shelfSeen() {
        change(.changed) { garden in
            garden.shelfSeen()
            return []
        }
    }

    @discardableResult
    func remove(_ pot: Int) -> Bool {
        !change(.removed) { $0.remove(pot) }.isEmpty
    }

    /// Empties every pot with a dead plant. Living plants and seeds in the soil stay.
    func clearDeadPots() {
        change(.clearedDead) { garden in
            let dead = garden.plants.filter { $0.value.isDead }.keys.sorted()
            return dead.flatMap { garden.remove($0) }
        }
    }

    /// A leaf or a stem the shears cut. It grows back, so the garden keeps nothing of it.
    func trimmed(_ pot: Int) {
        change(.trimmed(pot: pot)) { _ in [] }
    }

    /// A view's one line when something of the garden comes on screen.
    func saw(_ sighting: GardenSighting) {
        change(.saw(sighting)) { _ in [] }
    }

    /// The app went to the background, so a can left part poured is reported now.
    func appLeft() {
        change(.left) { _ in [] }
    }

    func setWatersItself(_ on: Bool) {
        change(.set(.watersItself, on: on)) { $0.setWatersItself(on) }
    }

    func setHidden(_ on: Bool, from store: PillStore) {
        let (days, today) = gardenDays(from: store)
        let held = garden.seedsWhenHidden
        change(.set(.hidden, on: on)) { $0.setHidden(on, days: days, today: today) }
        // Counted after showing, which first settles any day the hidden garden had not seen.
        seedsSavedToast = on ? nil : held.map { max(0, garden.seeds - $0) }
    }

    /// What today's pill does for the garden, for the pill taken screen, which opens before the
    /// log. Nil for a late log, a frozen garden, or a pill that pays no seed. Nothing is kept.
    func pillRow(after log: PillStore.TodayLog?, from store: PillStore) -> GardenPillRow? {
        guard case .due = log else { return nil }
        #if DEBUG
        if let sample {
            let today = DayStamp(store.today)
            return garden.pillRow(settling: [GardenDay(day: today, kind: .onTrack, streak: sample.streakTakingToday)], today: today)
        }
        #endif
        let (days, today) = gardenDays(from: store, takingToday: true)
        return garden.pillRow(settling: days, today: today)
    }

    /// What today is when it has nothing to take, for the hint row and the Home card. A debug
    /// sample does not follow the pack, so it brings its own.
    func rest(from store: PillStore) -> GardenHint.Rest? {
        #if DEBUG
        if let sample { return sample.rest }
        #endif
        return GardenHint.Rest(store.scheduleSnapshot(for: store.today))
    }

    /// The log from the garden's first day. A debug sample settles against none of it.
    private func gardenDays(from store: PillStore, takingToday: Bool = false) -> (days: [GardenDay], today: DayStamp) {
        guard followsStreak else { return ([], garden.today ?? DayStamp(store.today)) }
        return (store.gardenDays(after: garden.firstDay.map { $0.advanced(by: -1) }, takingToday: takingToday), DayStamp(store.today))
    }

    #if DEBUG
    /// A sample stops following the streak until relaunch. Starting over follows it again.
    func take(_ request: DebugRequest) {
        switch request {
        case .show(let sample, let today):
            self.sample = sample
            garden = sample.garden(today: today)
            if let owesNote = sample.owesDriedOutNote { setDriedOutNoteSeen(!owesNote) }
            debugPlanting = sample.planting
        case .startOver:
            sample = nil
            garden = Garden()
            setDriedOutNoteSeen(false)
            debugPlanting = .idle
        case .act(let link):
            debugAction = link
            return
        }
        save()
        report = GardenReport(baseline: garden)
        saveReport()
    }
    #endif

    /// Every change to the garden, and every look at it, passes here, so each is saved and
    /// reported once.
    @discardableResult
    private func change(_ moment: GardenMoment, _ body: (inout Garden) -> [GardenChange]) -> [GardenChange] {
        let before = garden
        var next = garden
        let changes = body(&next)
        if next != garden {
            garden = next
            save()
        }
        let reported = report
        let batch = report.record(moment, changes: changes, before: before, after: garden, today: DayStamp(PillieClock.now), switchIsOn: GardenSwitch.isOn)
        if report != reported { saveReport() }
        for (index, event) in batch.events.enumerated() {
            telemetry.garden(event, person: index == 0 ? batch.person : nil)
        }
        return changes
    }

    private func save() {
        do {
            defaults.set(try JSONEncoder().encode(garden), forKey: Self.storageKey)
        } catch {
            telemetry.trackError(.garden, error: error, context: ["operation": "save"])
        }
    }

    private func saveReport() {
        do {
            defaults.set(try JSONEncoder().encode(report), forKey: Self.reportKey)
        } catch {
            telemetry.trackError(.garden, error: error, context: ["operation": "save_report"])
        }
    }
}

extension GardenPlant {
    /// The rig's growth, 0 planted to 4 grown.
    var growth: Double { Double(stage.rawValue) }
    /// The rig's dryness, 0 fresh to 4 dead.
    var dryness: Double { Double(condition.rawValue) }
}

private extension GardenHint.Rest {
    /// Nil on a day with something to take. Only a pill pack numbers its break days: a patch or
    /// ring week off starts on the hormone-active day it comes off, so its count would be one off.
    init?(_ snapshot: PillScheduleSnapshot?) {
        guard let snapshot, !snapshot.countsTowardAdherence else { return nil }
        let pack = snapshot.pack
        let day = snapshot.cycleDayIndex - pack.activeDays + 1
        let days = pack.cycleLength - pack.activeDays
        if snapshot.isBreak, pack.method == .pill, days > 0, (1...days).contains(day) {
            self = .breakDay(day, of: days)
        } else {
            self = .day
        }
    }
}
