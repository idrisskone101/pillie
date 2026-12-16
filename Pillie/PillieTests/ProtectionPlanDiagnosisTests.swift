//
//  ProtectionPlanDiagnosisTests.swift
//  PillieTests
//
//  Covers the Personalized Diagnosis slice (#78): the deterministic Primary
//  Distraction derivation, the protected-apps list, and the method-aware,
//  privacy-safe copy of the Draft Pill Protection Plan. Value types only, so there
//  is no main-actor `@Observable` deinit hazard in the test host.
//

import XCTest

@testable import Pillie

final class ProtectionPlanDiagnosisTests: XCTestCase {
    // MARK: - DistractionApp (the canonical named-app vocabulary)

    func testDistractionAppDisplayNamesAndCanonicalPriorityOrder() {
        // Canonical priority is the declaration order: scroll-first apps outrank
        // Messages, so a tie always resolves the same way.
        XCTAssertEqual(
            DistractionApp.allCases,
            [.tiktok, .instagram, .snapchat, .youtube, .x, .messages]
        )
        XCTAssertEqual(
            DistractionApp.allCases.map(\.displayName),
            ["TikTok", "Instagram", "Snapchat", "YouTube", "X", "Messages"]
        )
        XCTAssertEqual(
            DistractionApp.allCases.map(\.icon),
            [.music, .photo, .camera, .play, .hash, .chat],
            "Each app gets its own neutral icon on the protected-apps row."
        )
    }

    // MARK: - Primary Distraction: draft-blocked-apps tier (slice 1)

    func testPrimaryDistractionPrefersDraftBlockedAppsByCanonicalPriority() {
        // Both named in the "which apps should Pillie block" answer — the highest
        // canonical priority (TikTok) wins, regardless of Set ordering.
        let primary = ProtectionPlanDiagnosisEngine.primaryDistraction(
            distractionChoices: [],
            draftBlockedApps: [.instagram, .tiktok]
        )
        XCTAssertEqual(primary, .app(.tiktok))
    }

    func testPrimaryDistractionResolvesCanonicalTieBreakDeterministically() {
        // Instagram outranks YouTube outranks X.
        let primary = ProtectionPlanDiagnosisEngine.primaryDistraction(
            distractionChoices: [],
            draftBlockedApps: [.youtube, .x, .instagram]
        )
        XCTAssertEqual(primary, .app(.instagram))
    }

    func testPrimaryDistractionMapsTheDraftMessagesCategoryToMessages() {
        let primary = ProtectionPlanDiagnosisEngine.primaryDistraction(
            distractionChoices: [],
            draftBlockedApps: [.messages]
        )
        XCTAssertEqual(primary, .app(.messages))
    }

    // MARK: - Primary Distraction: distraction-choices fallback tier (slice 2)

    func testPrimaryDistractionFallsBackToDistractionChoicesWhenNoDraftApps() {
        // Draft answer is categories-only (no named app), so the named apps from the
        // Distraction Choices answer are used instead.
        let primary = ProtectionPlanDiagnosisEngine.primaryDistraction(
            distractionChoices: [.youtube, .tiktok],
            draftBlockedApps: [.shortVideos, .games]
        )
        XCTAssertEqual(primary, .app(.tiktok))
    }

    func testDraftBlockedAppsOutrankDistractionChoices() {
        // The draft-blocked tier wins even when a distraction choice has a higher
        // canonical priority: the user's explicit "block this" answer is preferred.
        let primary = ProtectionPlanDiagnosisEngine.primaryDistraction(
            distractionChoices: [.tiktok],
            draftBlockedApps: [.instagram]
        )
        XCTAssertEqual(primary, .app(.instagram))
    }

    // MARK: - Primary Distraction: safe generic fallback (slice 3)

    func testPrimaryDistractionIsGenericWhenOnlyCategoriesSelected() {
        let primary = ProtectionPlanDiagnosisEngine.primaryDistraction(
            distractionChoices: [],
            draftBlockedApps: [.shortVideos, .socialFeeds, .games]
        )
        XCTAssertEqual(primary, .generic)
    }

    func testPrimaryDistractionIsGenericWhenOnlyBehaviorsSelected() {
        let primary = ProtectionPlanDiagnosisEngine.primaryDistraction(
            distractionChoices: [.snooze, .busy, .forget],
            draftBlockedApps: []
        )
        XCTAssertEqual(primary, .generic)
    }

    func testPrimaryDistractionIsGenericForOtherOnly() {
        let primary = ProtectionPlanDiagnosisEngine.primaryDistraction(
            distractionChoices: [.other],
            draftBlockedApps: [.other]
        )
        XCTAssertEqual(primary, .generic)
    }

    func testPrimaryDistractionIsGenericWhenNothingSelected() {
        let primary = ProtectionPlanDiagnosisEngine.primaryDistraction(
            distractionChoices: [],
            draftBlockedApps: []
        )
        XCTAssertEqual(primary, .generic)
    }

    func testPrimaryDistractionDisplayNameAndSpecificity() {
        XCTAssertEqual(PrimaryDistraction.app(.tiktok).displayName, "TikTok")
        XCTAssertTrue(PrimaryDistraction.app(.tiktok).isSpecific)
        XCTAssertEqual(PrimaryDistraction.generic.displayName, "Distracting apps")
        XCTAssertFalse(PrimaryDistraction.generic.isSpecific)
    }

    // MARK: - Protected apps list (slice 4)

    func testProtectedAppsAreCanonicalOrderedAndDeduped() {
        let apps = ProtectionPlanDiagnosisEngine.protectedApps(
            distractionChoices: [.tiktok, .instagram],
            draftBlockedApps: [.x, .tiktok]
        )
        // Union of {tiktok, instagram} and {x, tiktok}, canonical-ordered, deduped.
        XCTAssertEqual(apps, [.tiktok, .instagram, .x])
    }

    func testProtectedAppsAreCappedAtThree() {
        let apps = ProtectionPlanDiagnosisEngine.protectedApps(
            distractionChoices: [],
            draftBlockedApps: [.tiktok, .instagram, .youtube, .x, .snapchat]
        )
        // Canonical order is tiktok, instagram, snapchat, youtube, x → first three.
        XCTAssertEqual(apps, [.tiktok, .instagram, .snapchat])
    }

    func testProtectedAppsAreEmptyWhenNoNamedAppsSelected() {
        let apps = ProtectionPlanDiagnosisEngine.protectedApps(
            distractionChoices: [.snooze, .other],
            draftBlockedApps: [.shortVideos, .games]
        )
        XCTAssertTrue(apps.isEmpty)
    }

    // MARK: - Method-aware diagnosis copy (slice 5)

    private func diagnosis(
        primary: PrimaryDistraction = .app(.tiktok),
        protectedApps: [DistractionApp] = [.tiktok, .instagram, .x],
        method: ContraceptiveMethod,
        time: String = "8:00 AM",
        help: OnboardingHelp? = nil
    ) -> ProtectionPlanDiagnosis {
        ProtectionPlanDiagnosis(
            primaryDistraction: primary,
            protectedApps: protectedApps,
            method: method,
            dueActionTimeText: time,
            help: help
        )
    }

    func testDiagnosisHeadlineUsesTheMethodWord() {
        for method in ContraceptiveMethod.allCases {
            XCTAssertEqual(diagnosis(method: method).headline, "Your reminder plan")
        }
    }

    func testDiagnosisLeadLineNamesThePrimaryDistractionAndDueActionTime() {
        let lead = diagnosis(primary: .app(.tiktok), method: .pill, time: "8:00 AM").leadLine
        XCTAssertEqual(lead, "Based on the routine you picked.")
    }

    func testDiagnosisLeadLineIsMethodAwareForPatchAndRing() {
        XCTAssertEqual(diagnosis(method: .patch).leadLine, "Based on the routine you picked.")
        XCTAssertEqual(diagnosis(method: .ring).leadLine, "Based on the routine you picked.")
    }

    func testDiagnosisGenericLeadLineAvoidsNamingAnApp() {
        let lead = diagnosis(primary: .generic, protectedApps: [], method: .pill).leadLine
        XCTAssertEqual(lead, "Based on the routine you picked.")
        XCTAssertFalse(lead.contains("TikTok"))
    }

    func testDiagnosisNeverLeaksPillWordingForPatchOrRing() {
        // The #77 contract: no pill-specific wording in a patch/ring plan. The brand
        // "Pillie" legitimately starts with "pill", so scrub it before scanning —
        // any remaining "pill" is a real leak.
        for method in [ContraceptiveMethod.patch, .ring] {
            let scrubbed = diagnosis(method: method).visibleCopy
                .joined(separator: " ").lowercased()
                .replacingOccurrences(of: "pillie", with: "")
            XCTAssertFalse(scrubbed.contains("pill"), "\(method) plan leaked pill wording.")
        }
    }

    func testLockMechanismSummaryIsGenericAndMethodAware() {
        let summary = "The apps you pick pause after a reminder. They come back when you check in."
        let pill = diagnosis(primary: .app(.tiktok), method: .pill).lockMechanismSummary
        XCTAssertEqual(pill, summary)
        XCTAssertFalse(pill.contains("TikTok"), "Summary must not name a specific app: \(pill)")

        XCTAssertEqual(diagnosis(method: .patch).lockMechanismSummary, summary)
        XCTAssertEqual(diagnosis(method: .ring).lockMechanismSummary, summary)
    }

    func testDiagnosisCardValuesReflectTheDerivedPlan() {
        let plan = diagnosis(primary: .app(.tiktok), protectedApps: [.tiktok, .instagram, .x], method: .pill, time: "8:00 AM")
        XCTAssertEqual(plan.mainRiskValue, "TikTok")
        XCTAssertEqual(plan.windowValue, "8:00 AM")
        XCTAssertEqual(plan.protectionModeValue, "Reminders")
        XCTAssertEqual(plan.protectedAppsLabel, "TikTok, Instagram, X")
    }

    func testDiagnosisGenericCardValuesFallBackSafely() {
        let plan = diagnosis(primary: .generic, protectedApps: [], method: .pill)
        XCTAssertEqual(plan.mainRiskValue, "Distracting apps")
        XCTAssertFalse(plan.protectedAppsLabel.isEmpty)
    }

    // MARK: - Detected signals (analyze chips) + strategy points (verified card)

    func testDetectedSignalsReflectPrimaryDistractionAndTime() {
        let plan = diagnosis(primary: .app(.tiktok), method: .pill, time: "8:00 AM", help: .garden)
        XCTAssertEqual(plan.detectedSignals, ["TikTok", "8:00 AM"], "Her help pick leads the plan, not the chips.")
    }

    func testDetectedSignalsDrawFromHabitAnswers() {
        // The analyzing chips reflect the user's own answers, so the plan feels built
        // from what they told us.
        let plan = ProtectionPlanDiagnosis(
            primaryDistraction: .app(.tiktok),
            protectedApps: [.tiktok],
            method: .pill,
            dueActionTimeText: "9:30 PM",
            help: nil,
            distractionChoices: [.tiktok, .snooze, .forget]
        )
        let chips = plan.detectedSignals
        XCTAssertEqual(Array(chips.prefix(2)), ["TikTok", "9:30 PM"])
        // The habit chips come from a Set, so only their membership is stable.
        XCTAssertEqual(Set(chips.dropFirst(2)), ["I swipe reminders away", "It just slips my mind"])
        XCTAssertLessThanOrEqual(chips.count, 6, "Chips are capped so the scan stays readable.")
        XCTAssertEqual(Set(chips).count, chips.count, "Chips must be de-duplicated.")
    }

    func testDetectedSignalsWithNoAnswersAreTheRiskAndTime() {
        let plan = ProtectionPlanDiagnosis(
            primaryDistraction: .generic,
            protectedApps: [],
            method: .pill,
            dueActionTimeText: "8:00 AM",
            help: nil,
            distractionChoices: []
        )
        XCTAssertEqual(plan.detectedSignals, ["Distracting apps", "8:00 AM"])
    }

    func testStrategyLockPointIsTimeAwareMethodAwareAndNamesNoBrand() {
        let points = diagnosis(
            primary: .app(.tiktok),
            protectedApps: [.tiktok, .instagram],
            method: .pill,
            time: "9:30 PM"
        ).strategyPoints
        XCTAssertEqual(points.count, 3)
        XCTAssertEqual(points[0], "Based on the routine you picked.")
        XCTAssertEqual(
            points[1],
            "The apps you pick pause after a reminder. They come back when you check in."
        )
        for brand in ["TikTok", "Instagram", "Snapchat", "YouTube"] {
            XCTAssertFalse(points[1].contains(brand), "Strategy copy must not name a brand: \(points[1])")
        }
    }

    func testEachHelpPickLeadsThePlanWithItsOwnLine() {
        let leads: [(OnboardingHelp, String)] = [
            (.keepRinging, "onboarding.plan.lead.keep_ringing"),
            (.streak, "onboarding.plan.lead.streak"),
            (.garden, "onboarding.plan.lead.garden"),
            (.remindersOnly, "onboarding.plan.lead.reminders_only"),
        ]
        let unanswered = diagnosis(method: .pill).strategyPoints
        for (help, key) in leads {
            let points = diagnosis(method: .pill, help: help).strategyPoints
            XCTAssertEqual(points.first, PillieLocalization.string(key), "\(help)")
            XCTAssertNotEqual(points.first, key, "\(help)'s lead must be in the string catalog.")
            XCTAssertEqual(Array(points.dropFirst()), unanswered, "\(help) adds its lead and keeps the rest.")
        }
    }

    func testPausingAppsLeadsWithTheAppLineOnce() {
        let appLine = "The apps you pick pause after a reminder. They come back when you check in."
        let points = diagnosis(method: .pill, help: .pauseApps).strategyPoints
        XCTAssertEqual(points, [
            appLine,
            "Based on the routine you picked.",
            diagnosis(method: .pill).disclaimer,
        ])
        XCTAssertEqual(points.filter { $0 == appLine }.count, 1)
    }

    func testDiagnosisCopyUsesNoEmDashes() {
        // Brand voice: never use em dashes anywhere in the user-facing plan copy.
        for line in diagnosis(method: .pill).visibleCopy {
            XCTAssertFalse(line.contains("\u{2014}"), "Copy must not use em dashes: \(line)")
        }
    }

    func testStrategyDisclaimerPointMentionsSettings() {
        let plan = diagnosis(primary: .app(.tiktok), protectedApps: [.tiktok], method: .pill, time: "9:30 PM")
        XCTAssertTrue(
            plan.strategyPoints[2].contains("Settings"),
            "Disclaimer explains the draft can be edited later: \(plan.strategyPoints[2])"
        )
    }

    func testStrategyLockPointUsesGenericPhrasingWhenNoNamedApp() {
        let points = diagnosis(primary: .generic, protectedApps: [], method: .pill).strategyPoints
        XCTAssertEqual(points[0], "Based on the routine you picked.")
    }

    // MARK: - Safe-copy boundary (slice 6)

    func testDiagnosisCopyHasNoFakeStatsOrMedicalClaims() {
        // Both the specific and generic variants must stay clear of invented scores,
        // stats, and medical-risk claims. App names are the user's own answer (safe).
        let specific = diagnosis(method: .pill).visibleCopy
        let generic = diagnosis(primary: .generic, protectedApps: [], method: .pill).visibleCopy
        for line in specific + generic {
            assertNoMedicalOrFakeClaims(line)
        }
    }

    func testGenericFallbackNeverEchoesARawOtherAnswer() {
        // Other / non-app answers must derive to .generic, and the rendered plan must
        // never echo a raw "Other" selection back at the user (no free-text leak —
        // acceptance criterion #3: avoid raw sensitive detail).
        let primary = ProtectionPlanDiagnosisEngine.primaryDistraction(
            distractionChoices: [.other],
            draftBlockedApps: [.other]
        )
        XCTAssertEqual(primary, .generic)

        let plan = diagnosis(primary: primary, protectedApps: [], method: .pill)
        let joined = plan.visibleCopy.joined(separator: " ").lowercased()
        XCTAssertFalse(joined.contains("other"), "Generic copy must not echo a raw Other answer: \(joined)")
        XCTAssertEqual(plan.mainRiskValue, "Distracting apps")
    }

    // MARK: - Helpers

    private func assertNoMedicalOrFakeClaims(
        _ line: String,
        file: StaticString = #filePath,
        line lineNumber: UInt = #line
    ) {
        let banned = ["doctor", "prescri", "diagnos", "guarantee", "clinically", "% of users", "fda"]
        let lowered = line.lowercased()
        for term in banned {
            XCTAssertFalse(
                lowered.contains(term),
                "Diagnosis copy must avoid medical/fake claims; found \"\(term)\" in: \(line)",
                file: file,
                line: lineNumber
            )
        }
        XCTAssertFalse(line.contains("%"), "Diagnosis copy must not invent stats: \(line)", file: file, line: lineNumber)
    }
}
