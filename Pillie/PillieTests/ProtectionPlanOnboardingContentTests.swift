//
//  ProtectionPlanOnboardingContentTests.swift
//  PillieTests
//
//  Verifies the onboarding copy matches the Superdesign drafts and respects Pillie's
//  privacy boundary (no medical claims). Value-type only, so it runs without a host
//  crash.
//

import XCTest

@testable import Pillie

final class ProtectionPlanOnboardingContentTests: XCTestCase {
    private let english = Locale(identifier: "en_US")

    // MARK: - Welcome

    func testWelcomeContentMatchesCurrentReminderFirstCopy() {
        let content = ProtectionPlanWelcomeContent.localized(locale: english)
        XCTAssertEqual(
            content.title,
            PillieLocalization.string("onboarding.welcome.title", locale: english)
        )
        XCTAssertEqual(
            content.primaryCTA,
            PillieLocalization.string("global.action.get_started", locale: english)
        )
        XCTAssertEqual(
            content.subtitle,
            PillieLocalization.string("onboarding.welcome.subtitle", locale: english)
        )
    }

    func testWelcomeContentHasNoMedicalOrFakeUrgencyLanguage() {
        for line in ProtectionPlanWelcomeContent.localized(locale: english).visibleCopy {
            assertNoMedicalOrFakeClaims(line)
        }
    }

    // MARK: - Personalized Diagnosis (#78)

    func testDiagnosisContentUsesAnalyzeThenVerifyCopyNotAClinicalReadout() {
        let content = ProtectionPlanDiagnosisContent.localized(locale: english)
        XCTAssertEqual(content.eyebrow, "Next")
        XCTAssertEqual(content.analyzingTitle, "Your plan, ready to go")
        XCTAssertEqual(content.analyzingSubtitle, "Built around your routine.")
        XCTAssertEqual(content.protectedAppsHeader, "Apps to pause")
        XCTAssertEqual(content.primaryCTA, "Continue")
        // The word "diagnosis" must never reach the user — the screen reveals a plan.
        for line in content.visibleCopy {
            XCTAssertFalse(line.lowercased().contains("diagnos"), "User copy must not say diagnosis: \(line)")
        }
    }

    func testDiagnosisContentHasNoMedicalOrFakeStatLanguage() {
        for line in ProtectionPlanDiagnosisContent.localized(locale: english).visibleCopy {
            assertNoMedicalOrFakeClaims(line)
            XCTAssertFalse(line.contains("%"), "Diagnosis copy must not invent stats: \(line)")
        }
    }

    // MARK: - Mechanism Proof (#78)

    func testMechanismProofShowsTheThreeStepLoopInOrder() {
        let content = ProtectionPlanMechanismProofContent(method: .pill, locale: english)
        XCTAssertEqual(content.steps.map(\.phase), ["Reminder", "App blocking", "Check in"])
        // Beat 1 rings, beat 2 locks, beat 3 unlocks — the cause/effect loop.
        XCTAssertEqual(content.trigger.title, "Your reminder goes off")
        XCTAssertTrue(content.enforce.title.lowercased().contains("pause"))
        XCTAssertTrue(content.release.title.lowercased().contains("check in"))
        XCTAssertEqual(content.replayCTA, "Replay")
        XCTAssertEqual(content.continueCTA, "Continue")
    }

    func testMechanismProofIsMethodAwareInCopyAndCTA() {
        XCTAssertEqual(
            Set(ContraceptiveMethod.allCases.map {
                ProtectionPlanMechanismProofContent(method: $0, locale: english).headline
            }).count,
            1,
            "The shared explanation should stay compact while the action remains method-aware."
        )

        XCTAssertEqual(ProtectionPlanMechanismProofContent(method: .pill, locale: english).markTakenCTA, "I took my pill")
        XCTAssertEqual(ProtectionPlanMechanismProofContent(method: .patch, locale: english).markTakenCTA, "I changed my patch")
        XCTAssertEqual(ProtectionPlanMechanismProofContent(method: .ring, locale: english).markTakenCTA, "I checked my ring")
    }

    func testMechanismProofPresentsCompleteIdiomaticGermanCopy() {
        let german = Locale(identifier: "de_DE")
        let content = ProtectionPlanMechanismProofContent(method: .pill, locale: german)

        XCTAssertEqual(content.eyebrow, "So funktioniert’s")
        XCTAssertEqual(
            content.headline,
            "Deine Apps sind in der Sekunde wieder offen, in der du abhakst."
        )
        XCTAssertEqual(
            content.steps.map { [$0.phase, $0.title, $0.detail] },
            [
                ["Erinnerung", "Deine Erinnerung klingelt", "Eine sanfte Erinnerung zu der Zeit, die du gewählt hast."],
                ["App-Sperre", "Apps pausieren, die dich ablenken", "Die Apps, die du gewählt hast, bleiben pausiert, bis du abhakst."],
                ["Abhaken", "Zum Abhaken tippen", "Deine Apps sind sofort zurück."],
            ]
        )
        XCTAssertEqual(content.lockedLabel, "Pausiert")
        XCTAssertEqual(content.markTakenCTA, "Ich habe meine Pille genommen")
        XCTAssertEqual(
            ProtectionPlanMechanismProofContent(method: .patch, locale: german).markTakenCTA,
            "Ich habe mein Pflaster gewechselt"
        )
        XCTAssertEqual(
            ProtectionPlanMechanismProofContent(method: .ring, locale: german).markTakenCTA,
            "Ich habe meinen Ring geprüft"
        )
        XCTAssertEqual(content.replayCTA, "Noch einmal")
        XCTAssertEqual(content.continueCTA, "Weiter")
        XCTAssertEqual(content.footer, "Teil deines Pillie-Erinnerungsplans.")
        XCTAssertEqual(
            content.unlockedConfirmation,
            "Erledigt. Deine Apps gehören wieder dir."
        )
        XCTAssertEqual(
            content.replayAccessibilityHint,
            "Spielt die Demo der App-Sperre noch einmal ab."
        )
        XCTAssertFalse(content.visibleCopy.joined(separator: " ").contains("How it works"))
    }

    func testMechanismProofNeverLeaksPillWordingForPatchOrRing() {
        // The #77 contract: no pill-specific wording in a patch/ring plan. The brand
        // "Pillie" legitimately starts with "pill", so scrub it before scanning —
        // any remaining "pill" is a real leak (pill / pill time / your pill / take
        // your pill).
        for method in [ContraceptiveMethod.patch, .ring] {
            let scrubbed = ProtectionPlanMechanismProofContent(method: method, locale: english)
                .visibleCopy.joined(separator: " ").lowercased()
                .replacingOccurrences(of: "pillie", with: "")
            XCTAssertFalse(scrubbed.contains("pill"), "\(method) proof leaked pill wording.")
        }
    }

    func testMechanismProofContentHasNoMedicalOrFakeStatLanguage() {
        for method in ContraceptiveMethod.allCases {
            for line in ProtectionPlanMechanismProofContent(method: method, locale: english).visibleCopy {
                assertNoMedicalOrFakeClaims(line)
                XCTAssertFalse(line.contains("%"), "Proof copy must not invent stats: \(line)")
            }
        }
    }

    // MARK: - Helpers

    private func assertNoMedicalOrFakeClaims(
        _ line: String,
        file: StaticString = #filePath,
        line lineNumber: UInt = #line
    ) {
        let banned = ["doctor", "prescri", "diagnos", "guarantee", "clinically", "% of users", "FDA"]
        let lowered = line.lowercased()
        for term in banned {
            XCTAssertFalse(
                lowered.contains(term.lowercased()),
                "Copy must avoid medical/fake claims; found \"\(term)\" in: \(line)",
                file: file,
                line: lineNumber
            )
        }
    }
}
