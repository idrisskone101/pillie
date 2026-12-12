import Foundation
import Testing
@testable import Pillie

/// The garden's events as PostHog receives them (ENG-301): through `ProductAnalyticsTelemetry`,
/// `AnalyticsManager` and the client, with every property. When each is sent, and only once, is
/// `GardenReportTests`, which runs on Linux. Serialized because the store tests set the garden switch.
@Suite(.serialized)
struct GardenAnalyticsTests {
    // Process-lifetime retention: deallocating a @MainActor class mid-test crashes the Xcode 27 beta host.
    private static var kept: [AnyObject] = []

    private static let wall = GardenEvent.Wall(
        plantsAlive: 3, plantsDead: 1, potsEmpty: 6, shelvesOpen: 2, seeds: 12, condition: .thirsty, can: .part
    )

    private func capture(_ send: (ProductAnalyticsTelemetry) -> Void) -> [ProductAnalyticsSpy.Event] {
        let (telemetry, client) = spied()
        send(telemetry)
        return client.events
    }

    /// Telemetry through the real `AnalyticsManager` into a spy client.
    private func spied() -> (ProductAnalyticsTelemetry, ProductAnalyticsSpy) {
        let client = ProductAnalyticsSpy()
        let defaults = Self.freshDefaults()
        let analytics = AnalyticsManager(
            defaults: defaults,
            client: client,
            infoDictionary: ["PostHogProjectToken": "test-token", "PostHogHost": "https://us.i.posthog.com"]
        )
        Self.kept += [analytics, client]
        analytics.configure()
        return (ProductAnalyticsTelemetry(analytics: analytics, isPlus: { true }, attribution: StubAnalyticsAttribution()), client)
    }

    private static func freshDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: "GardenAnalyticsTests.\(UUID().uuidString)")!
        kept.append(defaults)
        return defaults
    }

    private func sent(_ event: GardenEvent, person: GardenPersonState? = nil) -> ProductAnalyticsSpy.Event? {
        let events = capture { $0.garden(event, person: person) }
        #expect(events.count == 1)
        return events.first
    }

    // MARK: - One test per event

    @Test func gardenOpened() {
        let event = sent(.opened(source: .homeCard, wall: Self.wall))
        #expect(event?.name == "garden_opened")
        #expect(event?.properties == [
            "source": .string("home_card"),
            "plants_alive": .int(3),
            "plants_dead": .int(1),
            "pots_empty": .int(6),
            "shelves_open": .int(2),
            "seeds": .int(12),
            "condition": .string("thirsty"),
            "can": .string("part"),
            "is_plus": .bool(true),
        ])
        #expect(event?.personProperties == [:])
    }

    @Test func gardenOpenedFromWhatsNewSaysSo() {
        let event = sent(.opened(source: .whatsNew, wall: Self.wall))
        #expect(event?.properties["source"] == .string("whats_new"))
    }

    @Test func homeGardenCardViewed() {
        let event = sent(.homeCardViewed(Self.wall))
        #expect(event?.name == "home_garden_card_viewed")
        #expect(event?.properties == [
            "condition": .string("thirsty"),
            "can": .string("part"),
            "plants_alive": .int(3),
            "is_plus": .bool(true),
        ])
    }

    @Test func homeGardenCardTapped() {
        let event = sent(.homeCardTapped(.pour))
        #expect(event?.name == "home_garden_card_tapped")
        #expect(event?.properties == ["action": .string("pour"), "is_plus": .bool(true)])
    }

    @Test func gardenSeedsChanged() {
        let event = sent(.seedsChanged(amount: -1, reason: .undone, seeds: 4))
        #expect(event?.name == "garden_seeds_changed")
        #expect(event?.properties == [
            "amount": .int(-1),
            "reason": .string("undone"),
            "seeds": .int(4),
            "is_plus": .bool(true),
        ])
        #expect(sent(.seedsChanged(amount: 4, reason: .seventhDay, seeds: 9))?.properties["reason"] == .string("seventh_day"))
    }

    @Test func gardenWateredByHandSaysWhere() {
        let event = sent(.watered(method: .waterAll, plantsWatered: 7, plantsGrew: 5))
        #expect(event?.name == "garden_watered")
        #expect(event?.properties == [
            "method": .string("water_all"),
            "surface": .string("garden"),
            "plants_watered": .int(7),
            "plants_grew": .int(5),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenWateredByNobodyHasNoSurface() {
        let event = sent(.watered(method: .soakedIn, plantsWatered: 2, plantsGrew: 1))
        #expect(event?.properties == [
            "method": .string("soaked_in"),
            "plants_watered": .int(2),
            "plants_grew": .int(1),
            "is_plus": .bool(true),
        ])
        #expect(sent(.watered(method: .auto, plantsWatered: 1, plantsGrew: 0))?.properties["method"] == .string("auto"))
    }

    @Test func gardenSeedMenuOpened() {
        let event = sent(.seedMenuOpened(seeds: 3, potsEmpty: 4, blocked: .notEnoughSeeds))
        #expect(event?.name == "garden_seed_menu_opened")
        #expect(event?.properties == [
            "seeds": .int(3),
            "pots_empty": .int(4),
            "blocked": .string("not_enough_seeds"),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenPlantPlanted() {
        let event = sent(.plantPlanted(.tomato, price: 10, shelf: 2, seeds: 7, first: true))
        #expect(event?.name == "garden_plant_planted")
        #expect(event?.properties == [
            "plant": .string("tomato"),
            "group": .string("food"),
            "price": .int(10),
            "shelf": .int(2),
            "seeds": .int(7),
            "first": .bool(true),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenPlantGrown() {
        let event = sent(.plantGrown(.basil, days: 6))
        #expect(event?.name == "garden_plant_grown")
        #expect(event?.properties == [
            "plant": .string("basil"),
            "group": .string("herbs"),
            "days": .int(6),
            "is_plus": .bool(true),
        ])
    }

    @Test func aGrownPlantWithoutItsCansDaySendsNoDays() {
        #expect(sent(.plantGrown(.basil, days: nil))?.properties == [
            "plant": .string("basil"),
            "group": .string("herbs"),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenPlantCut() {
        let event = sent(.plantCut(.clearDead, .daisy, stage: .budding))
        #expect(event?.name == "garden_plant_cut")
        #expect(event?.properties == [
            "action": .string("clear_dead"),
            "plant": .string("daisy"),
            "stage": .string("budding"),
            "is_plus": .bool(true),
        ])
        #expect(sent(.plantCut(.trim, .rose, stage: .grown))?.properties["stage"] == .string("grown"))
    }

    @Test func gardenShelfZoomed() {
        let event = sent(.shelfZoomed(shelf: 4))
        #expect(event?.name == "garden_shelf_zoomed")
        #expect(event?.properties == ["shelf": .int(4), "is_plus": .bool(true)])
    }

    @Test func gardenShelfOfferViewed() {
        let event = sent(.shelfOfferViewed(shelf: 3, price: 25, seeds: 11, daysLeft: 5))
        #expect(event?.name == "garden_shelf_offer_viewed")
        #expect(event?.properties == [
            "shelf": .int(3),
            "price": .int(25),
            "seeds": .int(11),
            "days_left": .int(5),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenShelfUnlocked() {
        let bought = sent(.shelfUnlocked(shelf: 2, by: .seeds(price: 15)))
        #expect(bought?.name == "garden_shelf_unlocked")
        #expect(bought?.properties == [
            "shelf": .int(2),
            "method": .string("seeds"),
            "price": .int(15),
            "is_plus": .bool(true),
        ])
        #expect(sent(.shelfUnlocked(shelf: 3, by: .streak))?.properties == [
            "shelf": .int(3),
            "method": .string("streak"),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenConditionChanged() {
        let event = sent(.conditionChanged(from: .wilting, to: .dried, reason: .missedDay, plantsAlive: 4))
        #expect(event?.name == "garden_condition_changed")
        #expect(event?.properties == [
            "from": .string("wilting"),
            "to": .string("dried"),
            "reason": .string("missed_day"),
            "plants_alive": .int(4),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenWallDied() {
        let event = sent(.wallDied(plantsLost: 6, shelvesOpen: 2, seeds: 3))
        #expect(event?.name == "garden_wall_died")
        #expect(event?.properties == [
            "plants_lost": .int(6),
            "shelves_open": .int(2),
            "seeds": .int(3),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenCanOfferViewed() {
        let event = sent(.canOfferViewed(.seedRow, missedDays: GardenEvent.MissedDays(5), seeds: 8, canAfford: false))
        #expect(event?.name == "garden_can_offer_viewed")
        #expect(event?.properties == [
            "surface": .string("seed_row"),
            "missed_days": .int(3),
            "seeds": .int(8),
            "can_afford": .bool(false),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenCanBought() {
        let event = sent(.canBought(cans: 2, missedDays: GardenEvent.MissedDays(2), keptStreak: true, seeds: 1))
        #expect(event?.name == "garden_can_bought")
        #expect(event?.properties == [
            "surface": .string("garden"),
            "cans": .int(2),
            "missed_days": .int(2),
            "kept_streak": .bool(true),
            "seeds": .int(1),
            "is_plus": .bool(true),
        ])
    }

    @Test func aCanBoughtWithNoOfferSendsNoMissedDays() {
        #expect(sent(.canBought(cans: 1, missedDays: nil, keptStreak: false, seeds: 4))?.properties == [
            "surface": .string("garden"),
            "cans": .int(1),
            "kept_streak": .bool(false),
            "seeds": .int(4),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenLockedViewed() {
        let event = sent(.lockedViewed(plantsAlive: 2, seeds: 9, hadPlus: true))
        #expect(event?.name == "garden_locked_viewed")
        #expect(event?.properties == [
            "plants_alive": .int(2),
            "seeds": .int(9),
            "had_plus": .bool(true),
            "is_plus": .bool(true),
        ])
    }

    @Test func gardenSettingsAreSettingsChangeSaved() {
        let watersItself = sent(.settingSaved(.watersItself, enabled: true))
        #expect(watersItself?.name == "settings_change_saved")
        #expect(watersItself?.properties == [
            "source": .string("settings"),
            "setting": .string("garden_waters_itself"),
            "enabled": .bool(true),
            "is_plus": .bool(true),
        ])
        #expect(sent(.settingSaved(.hidden, enabled: false))?.properties == [
            "source": .string("settings"),
            "setting": .string("garden_hidden"),
            "enabled": .bool(false),
            "is_plus": .bool(true),
        ])
    }

    // MARK: - Person properties

    @Test func thePersonRidesTheEventAsSet() {
        let event = sent(.homeCardTapped(.open), person: GardenPersonState(state: .grown, plantsAlive: 4, shelvesOpen: 2))
        #expect(event?.properties == ["action": .string("open"), "is_plus": .bool(true)])
        #expect(event?.personProperties == [
            "garden_state": .string("grown"),
            "garden_plants_alive": .int(4),
            "garden_shelves_open": .int(2),
        ])
    }

    @Test func aHiddenGardenSetsOnlyItsState() {
        let event = sent(.settingSaved(.hidden, enabled: true), person: GardenPersonState(state: .hidden, plantsAlive: nil, shelvesOpen: nil))
        #expect(event?.personProperties == ["garden_state": .string("hidden")])
    }

    @Test func appLaunchedSetsTheGardenOnlyWhenTheSwitchGaveOne() {
        let launched = capture { $0.appLaunched(garden: GardenPersonState(state: .locked, plantsAlive: 1, shelvesOpen: 1)) }
        #expect(launched.map(\.name) == ["app_launched"])
        #expect(launched.first?.properties == ["is_plus": .bool(true)])
        #expect(launched.first?.personProperties == [
            "garden_state": .string("locked"),
            "garden_plants_alive": .int(1),
            "garden_shelves_open": .int(1),
        ])

        let off = capture { $0.appLaunched(garden: nil) }
        #expect(off.map(\.name) == ["app_launched"])
        #expect(off.first?.personProperties == [:])
    }

    // MARK: - Through the store

    #if DEBUG
    /// Day 4 of a run that planted a daisy on day 1 and watered it on days 1 to 3: the next can grows it.
    private static func daisyAboutToGrow() -> Garden {
        let calendar = Calendar(identifier: .gregorian)
        let days = (1...4).map { number in
            GardenDay(
                day: DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: number)) ?? .distantPast, calendar: calendar),
                kind: .onTrack,
                streak: number
            )
        }
        var garden = Garden()
        for end in 1...4 {
            _ = garden.follow(Array(days[..<end]), today: days[end - 1].day, hasPlus: true)
            if end == 1 { _ = garden.plant(.daisy, in: 0) }
            if end < 4 { _ = garden.pour(0) }
        }
        return garden
    }

    private static func savedDefaults(_ garden: Garden) throws -> UserDefaults {
        let defaults = freshDefaults()
        defaults.set(try JSONEncoder().encode(garden), forKey: "garden.v2")
        return defaults
    }

    private func withSwitch<Result>(_ on: Bool, _ body: () throws -> Result) rethrows -> Result {
        let was = GardenSwitch.isOn
        GardenSwitch.isOn = on
        defer { GardenSwitch.isOn = was }
        return try body()
    }

    @Test func aStoreSendsItsBatchWithThePersonOnTheFirstEventOnly() throws {
        let defaults = try Self.savedDefaults(Self.daisyAboutToGrow())
        let (telemetry, client) = spied()
        withSwitch(true) {
            let store = GardenStore(defaults: defaults, telemetry: telemetry)
            Self.kept.append(store)
            store.setWatersItself(true)
        }
        #expect(client.events == [
            ProductAnalyticsSpy.Event(
                name: "settings_change_saved",
                properties: [
                    "source": .string("settings"),
                    "setting": .string("garden_waters_itself"),
                    "enabled": .bool(true),
                    "is_plus": .bool(true),
                ],
                personProperties: [
                    "garden_state": .string("grown"),
                    "garden_plants_alive": .int(1),
                    "garden_shelves_open": .int(1),
                ]
            ),
            ProductAnalyticsSpy.Event(
                name: "garden_plant_grown",
                properties: ["plant": .string("daisy"), "group": .string("flowers"), "days": .int(3), "is_plus": .bool(true)],
                personProperties: [:]
            ),
            ProductAnalyticsSpy.Event(
                name: "garden_watered",
                properties: ["method": .string("auto"), "plants_watered": .int(1), "plants_grew": .int(1), "is_plus": .bool(true)],
                personProperties: [:]
            ),
        ])
    }

    @Test func aStoreSavesItsReportSoTheNextStoreSendsNothingTwice() throws {
        let defaults = try Self.savedDefaults(Self.daisyAboutToGrow())
        let (telemetry, client) = spied()
        withSwitch(true) {
            let first = GardenStore(defaults: defaults, telemetry: telemetry)
            first.setWatersItself(true)
            let next = GardenStore(defaults: defaults, telemetry: telemetry)
            Self.kept += [first, next]
            next.setWatersItself(true)
        }
        #expect(client.events.suffix(1) == [
            ProductAnalyticsSpy.Event(
                name: "settings_change_saved",
                properties: [
                    "source": .string("settings"),
                    "setting": .string("garden_waters_itself"),
                    "enabled": .bool(true),
                    "is_plus": .bool(true),
                ],
                personProperties: [:]
            ),
        ])
        #expect(client.events.map(\.name) == ["settings_change_saved", "garden_plant_grown", "garden_watered", "settings_change_saved"])
    }

    @Test func aStoreWithTheSwitchOffSendsNothing() throws {
        let defaults = try Self.savedDefaults(Self.daisyAboutToGrow())
        let (telemetry, client) = spied()
        withSwitch(false) {
            let store = GardenStore(defaults: defaults, telemetry: telemetry)
            Self.kept.append(store)
            store.setWatersItself(true)
            store.saw(.tab(.tab))
            store.saw(.homeCard)
        }
        #expect(client.events == [])
    }

    /// SwiftUI may build a store more than once for one screen, so only the launch reports a
    /// garden that does not read.
    @Test func aGardenThatDoesNotReadIsReportedOnceAtLaunch() {
        let defaults = Self.freshDefaults()
        defaults.set(Data("not a garden".utf8), forKey: "garden.v2")
        let (telemetry, client) = spied()
        withSwitch(true) {
            Self.kept += [GardenStore(defaults: defaults, telemetry: telemetry), GardenStore(defaults: defaults, telemetry: telemetry)]
            #expect(client.events == [])
            _ = GardenStore.launchPerson(defaults: defaults, telemetry: telemetry)
        }
        #expect(client.events.map(\.name) == ["app_error"])
        #expect(client.events.first?.properties["domain"] == .string("garden"))
        #expect(client.events.first?.properties["operation"] == .string("read"))
    }
    #endif

    // MARK: - Failures and privacy

    @Test func aGardenFailureIsAnAppErrorInTheGardenDomain() {
        let events = capture { $0.trackError(.garden, error: NSError(domain: "GardenTests", code: 4), context: ["operation": "save"]) }
        #expect(events.map(\.name) == ["app_error"])
        #expect(events.first?.properties["domain"] == .string("garden"))
        #expect(events.first?.properties["operation"] == .string("save"))
        #expect(events.first?.properties["code"] == .int(4))
    }

    /// Steps and counts only (ADR 0001): no value is a date or a day, which `DayStamp` would send
    /// as a number like 20261209.
    @Test func noGardenPropertyIsADate() {
        let every: [GardenEvent] = [
            .opened(source: .seedRow, wall: Self.wall),
            .homeCardViewed(Self.wall),
            .homeCardTapped(.open),
            .seedsChanged(amount: 5, reason: .start, seeds: 5),
            .watered(method: .pour, plantsWatered: 1, plantsGrew: 1),
            .seedMenuOpened(seeds: 0, potsEmpty: 0, blocked: .noEmptyPot),
            .plantPlanted(.daisy, price: 5, shelf: 1, seeds: 0, first: false),
            .plantGrown(.daisy, days: 30),
            .plantCut(.remove, .daisy, stage: .planted),
            .shelfZoomed(shelf: 6),
            .shelfOfferViewed(shelf: 6, price: 85, seeds: 0, daysLeft: 99),
            .shelfUnlocked(shelf: 6, by: .seeds(price: 85)),
            .conditionChanged(from: .dried, to: .dead, reason: .corrected, plantsAlive: 0),
            .wallDied(plantsLost: 30, shelvesOpen: 6, seeds: 0),
            .canOfferViewed(.home, missedDays: GardenEvent.MissedDays(1), seeds: 10, canAfford: true),
            .canBought(cans: 1, missedDays: GardenEvent.MissedDays(3), keptStreak: false, seeds: 0),
            .lockedViewed(plantsAlive: 0, seeds: 0, hadPlus: false),
            .settingSaved(.watersItself, enabled: false),
        ]
        let values = every.flatMap { $0.properties.values }
        #expect(values.count == 63)
        for value in values {
            switch value {
            case .int(let number): #expect(abs(number) < 10_000)
            case .string(let text): #expect(text.allSatisfy { $0.isLetter || $0 == "_" })
            case .bool: break
            }
        }
    }
}
