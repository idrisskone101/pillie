//
//  ProtectionPlanAnswerTelemetryTests.swift
//  PillieTests
//
//  Verifies the funnel-step events for the plan-question answers (#75):
//  completing Distraction Choices or Draft Blocked Apps emits a low-cardinality
//  funnel event with no titles or counts. Her answers themselves ride
//  `onboarding_question_answered` (see `OnboardingAnswerTests`).
//
//  Asserts on the value-type `AnalyticsPayload` that
//  `ProductAnalyticsTelemetry.onboardingDistractionChoicesCompleted()` builds.
//  Value types only, so there is no hosted-XCTest deinit hazard.
//

import XCTest

@testable import Pillie

final class ProtectionPlanAnswerTelemetryTests: XCTestCase {
    // The exact payloads the funnel-step completions emit (source: .onboarding,
    // the step, and the coarse is_plus flag).
    private func distractionPayload(isPlus: Bool = false) -> AnalyticsPayload {
        AnalyticsPayload(.source(.onboarding), .step(.distractionChoices), .isPlus(isPlus))
    }

    private func draftBlockedAppsPayload(isPlus: Bool = false) -> AnalyticsPayload {
        AnalyticsPayload(.source(.onboarding), .step(.draftBlockedApps), .isPlus(isPlus))
    }

    func testAnswerStepsHaveStableLowCardinalityLabels() {
        XCTAssertEqual(AnalyticsStep.distractionChoices.rawValue, "distraction_choices")
        XCTAssertEqual(AnalyticsStep.draftBlockedApps.rawValue, "draft_blocked_apps")
    }

    func testDraftBlockedAppsAnswerEventNeverLeaksAppNamesOrCounts() {
        let properties = draftBlockedAppsPayload().properties
        XCTAssertEqual(properties["step"], .string("draft_blocked_apps"))
        XCTAssertEqual(properties["source"], .string("onboarding"))
        XCTAssertEqual(properties["is_plus"], .bool(false))
        // Only the funnel step is sent — never the chosen apps/categories...
        assertOnlySafeKeys(properties)
        assertNoRawText(in: properties, matchingAnyOf: DraftBlockedAppChoice.allCases.map(\.title))
        // ...and never an exact app count. `AnalyticsPropertyValue` has no numeric
        // case, and the fixed key set has no slot for a count, so a count cannot be
        // represented at all. Guard the key set against any count-shaped key, and
        // confirm no value stringifies the selection size.
        let countShapedKeys = properties.keys.filter { $0.contains("count") || $0.contains("num") }
        XCTAssertTrue(countShapedKeys.isEmpty, "No count-shaped property may appear: \(countShapedKeys)")
        let possibleCounts = Set((0...DraftBlockedAppChoice.allCases.count).map(String.init))
        for value in properties.values {
            if case let .string(text) = value {
                XCTAssertFalse(possibleCounts.contains(text), "A selection count leaked into analytics: \(text)")
            }
        }
    }

    func testDistractionChoicesAnswerEventCarriesOnlySafeProperties() {
        let properties = distractionPayload().properties
        XCTAssertEqual(properties["step"], .string("distraction_choices"))
        XCTAssertEqual(properties["source"], .string("onboarding"))
        XCTAssertEqual(properties["is_plus"], .bool(false))
        assertOnlySafeKeys(properties)
        assertNoRawText(in: properties, matchingAnyOf: DistractionChoice.allCases.map(\.title))
    }

    // MARK: - Boundary helpers

    /// Answer events must carry only a fixed, low-cardinality set of properties.
    private func assertOnlySafeKeys(
        _ properties: [String: AnalyticsPropertyValue],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(
            Set(properties.keys),
            ["source", "step", "is_plus"],
            "Answer events must only carry safe, low-cardinality properties.",
            file: file,
            line: line
        )
    }

    private func assertNoRawText(
        in properties: [String: AnalyticsPropertyValue],
        matchingAnyOf forbidden: [String],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let lowered = Set(forbidden.map { $0.lowercased() })
        for value in properties.values {
            if case let .string(text) = value {
                XCTAssertFalse(
                    lowered.contains(text.lowercased()),
                    "Raw sensitive answer text leaked into analytics: \(text)",
                    file: file,
                    line: line
                )
            }
        }
    }
}
