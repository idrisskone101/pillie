#if DEBUG
import Foundation
import Testing

@testable import Pillie

private func feature(_ id: String) -> WhatsNewFeature {
    WhatsNewFeature(id: id, labelKey: "\(id).label", titleKey: "\(id).title", art: .soundWave, tint: .lavender)
}

private func release(_ version: String, features: Int = 3, notes: Int = 2) -> WhatsNewRelease {
    WhatsNewRelease(
        version: AppVersion(version)!,
        eyebrowKey: "eyebrow",
        headlineKey: "headline",
        features: (0..<features).map { feature("f\($0)") },
        notes: (0..<notes).map { "note\($0)" }
    )
}

struct AppVersionTests {
    @Test func comparesNumberByNumberNotAsText() {
        #expect(AppVersion("2.10")! > AppVersion("2.9")!)
        #expect(AppVersion("3.0")! > AppVersion("2.2.3")!)
        #expect(AppVersion("3.0.1")! > AppVersion("3.0")!)
    }

    @Test func trailingZerosAreTheSameVersion() {
        #expect(AppVersion("3") == AppVersion("3.0.0"))
        #expect(AppVersion("3.0.0")!.description == "3.0")
        #expect(AppVersion("2.2.3")!.description == "2.2.3")
    }

    @Test func rejectsWhatIsNotAVersion() {
        #expect(AppVersion("") == nil)
        #expect(AppVersion("3.x") == nil)
        #expect(AppVersion("3..1") == nil)
    }
}

struct WhatsNewLayoutTests {
    @Test func notesAloneAreASheet() {
        let layout = WhatsNewLayout.make(for: release("3.0", features: 0, notes: 3))
        #expect(layout == .notesOnly(notes: ["note0", "note1", "note2"]))
        #expect(layout.isSheet)
    }

    @Test func nothingAtAllIsEmpty() {
        #expect(WhatsNewLayout.make(for: release("3.0", features: 0, notes: 0)) == .empty)
    }

    @Test func oneFeatureWithNotes() {
        let layout = WhatsNewLayout.make(for: release("3.0", features: 1, notes: 1))
        #expect(layout == .single(feature("f0"), notes: ["note0"]))
        #expect(!layout.isSheet)
    }

    @Test func oneFeatureAlone() {
        #expect(WhatsNewLayout.make(for: release("3.0", features: 1, notes: 0)) == .single(feature("f0"), notes: []))
    }

    @Test func twoFeaturesFillTheRightColumnWithOneTile() {
        #expect(WhatsNewLayout.make(for: release("3.0", features: 2, notes: 0))
            == .grid(primary: feature("f0"), side: .one(feature("f1")), extra: .none, notes: []))
    }

    @Test func threeFeaturesStackTwoOnTheRight() {
        #expect(WhatsNewLayout.make(for: release("3.0", features: 3, notes: 1))
            == .grid(primary: feature("f0"), side: .two(feature("f1"), feature("f2")), extra: .none, notes: ["note0"]))
    }

    @Test func fourthFeatureSpansASecondRow() {
        #expect(WhatsNewLayout.make(for: release("3.0", features: 4, notes: 0))
            == .grid(primary: feature("f0"), side: .two(feature("f1"), feature("f2")), extra: .one(feature("f3")), notes: []))
    }

    @Test func fiveFeaturesFillTheSecondRow() {
        #expect(WhatsNewLayout.make(for: release("3.0", features: 5, notes: 0))
            == .grid(
                primary: feature("f0"),
                side: .two(feature("f1"), feature("f2")),
                extra: .two(feature("f3"), feature("f4")),
                notes: []
            ))
    }

    @Test func sixFeaturesDrawFive() {
        let layout = WhatsNewLayout.make(for: release("3.0", features: 6, notes: 0))
        #expect(layout.features.map(\.id) == ["f0", "f1", "f2", "f3", "f4"])
    }

    @Test func everyCatalogEntryFitsThePanel() {
        for entry in WhatsNewCatalog.releases {
            #expect(entry.features.count <= 5, "\(entry.version) has more features than the panel draws")
            #expect(WhatsNewLayout.make(for: entry) != .empty, "\(entry.version) has nothing to show")
        }
    }

    @Test func versionThreeIsTheFullLaunch() {
        let entry = WhatsNewCatalog.releases.first { $0.version == AppVersion("3.0") }
        #expect(entry?.features.map(\.id) == ["garden", "new-look", "sounds", "missed-dose"])
        #expect(entry?.notes == ["whats_new.v3.note.improvements"])
        #expect(entry?.features.first?.destination == .garden)
        #expect(entry?.features.first?.isPlusOnly == false)

        guard let entry else { return }
        #expect(WhatsNewLayout.make(for: entry) == .grid(
            primary: entry.features[0],
            side: .two(entry.features[1], entry.features[2]),
            extra: .one(entry.features[3]),
            notes: entry.notes
        ))

        let sounds = entry.features.first { $0.id == "sounds" }
        #expect(sounds?.isPlusOnly == true)
        #expect(sounds?.destination == .reminderSound)

        let missedDose = entry.features.first { $0.id == "missed-dose" }
        #expect(missedDose?.destination == .missedDose)
        #expect(missedDose?.isPlusOnly == false)
    }
}

struct WhatsNewEligibilityTests {
    private let catalog = [release("3.0"), release("3.2")]

    private func state(
        current: String,
        lastSeen: String?,
        onboarded: Bool = true,
        splash: Bool = false,
        otherPresentation: Bool = false
    ) -> WhatsNewEligibility.State {
        WhatsNewEligibility.State(
            currentVersion: AppVersion(current)!,
            lastSeenVersion: lastSeen.flatMap(AppVersion.init),
            isOnboardingComplete: onboarded,
            isSplashShowing: splash,
            isOtherPresentationActive: otherPresentation
        )
    }

    @Test func existingUserUpdatingSeesTheEntry() {
        #expect(WhatsNewEligibility.evaluate(state(current: "3.0", lastSeen: nil), releases: catalog)
            == .show(release("3.0")))
    }

    @Test func dismissedEntryDoesNotShowAgain() {
        #expect(WhatsNewEligibility.evaluate(state(current: "3.0", lastSeen: "3.0"), releases: catalog)
            == .suppressed(.nothingUnseen))
    }

    @Test func skippedVersionsSeeOnlyTheLatestEntry() {
        #expect(WhatsNewEligibility.evaluate(state(current: "3.2.1", lastSeen: "2.2.3"), releases: catalog)
            == .show(release("3.2")))
    }

    @Test func releaseWithoutAnEntryShowsNothing() {
        #expect(WhatsNewEligibility.evaluate(state(current: "3.1", lastSeen: "3.0"), releases: catalog)
            == .suppressed(.nothingUnseen))
        #expect(WhatsNewEligibility.evaluate(state(current: "3.1", lastSeen: nil), releases: [])
            == .suppressed(.nothingUnseen))
    }

    @Test func currentVersionBelowTheEntryShowsNothing() {
        #expect(WhatsNewEligibility.evaluate(state(current: "2.2.3", lastSeen: nil), releases: catalog)
            == .suppressed(.nothingUnseen))
    }

    @Test func otherPresentationDefers() {
        #expect(WhatsNewEligibility.evaluate(
            state(current: "3.0", lastSeen: "2.2.3", otherPresentation: true),
            releases: catalog
        ) == .suppressed(.otherPresentation))
    }

    @Test func onboardingAndSplashWait() {
        #expect(WhatsNewEligibility.evaluate(state(current: "3.0", lastSeen: nil, onboarded: false), releases: catalog)
            == .suppressed(.stillOnboarding))
        #expect(WhatsNewEligibility.evaluate(state(current: "3.0", lastSeen: nil, splash: true), releases: catalog)
            == .suppressed(.splashShowing))
    }
}

struct WhatsNewSeenVersionTests {
    private func freshDefaults(_ name: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func freshInstallIsSeededCaughtUp() {
        let defaults = freshDefaults("WhatsNewSeenVersionTests.fresh")
        WhatsNewSeenVersion.seedForFreshInstallIfNeeded(
            hasExistingAppState: false,
            current: AppVersion("3.0")!,
            defaults: defaults
        )
        #expect(defaults.string(forKey: WhatsNewSeenVersion.storageKey) == "3.0")
        #expect(WhatsNewEligibility.evaluate(
            .init(
                currentVersion: AppVersion("3.0")!,
                lastSeenVersion: WhatsNewSeenVersion.lastSeen(defaults: defaults),
                isOnboardingComplete: true,
                isSplashShowing: false,
                isOtherPresentationActive: false
            ),
            releases: [release("3.0")]
        ) == .suppressed(.nothingUnseen))
    }

    @Test func existingUserStaysEligible() {
        let defaults = freshDefaults("WhatsNewSeenVersionTests.existing")
        WhatsNewSeenVersion.seedForFreshInstallIfNeeded(
            hasExistingAppState: true,
            current: AppVersion("3.0")!,
            defaults: defaults
        )
        #expect(defaults.object(forKey: WhatsNewSeenVersion.storageKey) == nil)
    }

    @Test func seedNeverOverwritesASeenVersion() {
        let defaults = freshDefaults("WhatsNewSeenVersionTests.kept")
        WhatsNewSeenVersion.markSeen(AppVersion("2.2.3")!, defaults: defaults)
        WhatsNewSeenVersion.seedForFreshInstallIfNeeded(
            hasExistingAppState: false,
            current: AppVersion("3.0")!,
            defaults: defaults
        )
        #expect(defaults.string(forKey: WhatsNewSeenVersion.storageKey) == "2.2.3")
    }

    @Test func updateShowsOnceThenStaysSeen() {
        let defaults = freshDefaults("WhatsNewSeenVersionTests.once")
        let catalog = [release("3.0")]
        func decide() -> WhatsNewEligibility.Decision {
            WhatsNewEligibility.evaluate(
                .init(
                    currentVersion: AppVersion("3.0")!,
                    lastSeenVersion: WhatsNewSeenVersion.lastSeen(defaults: defaults),
                    isOnboardingComplete: true,
                    isSplashShowing: false,
                    isOtherPresentationActive: false
                ),
                releases: catalog
            )
        }
        #expect(decide() == .show(release("3.0")))
        WhatsNewSeenVersion.markSeen(AppVersion("3.0")!, defaults: defaults)
        #expect(decide() == .suppressed(.nothingUnseen))
    }
}
#endif
