//
//  FirstToFinishTests.swift
//  PillieTests
//

import XCTest

@testable import Pillie

/// The onboarding plan screen waits for prices, but never longer than its cap.
final class FirstToFinishTests: XCTestCase {
    /// A network call wrapped in a continuation ignores cancellation, as this work does.
    func testTheCapEndsAWaitOnWorkThatIgnoresCancellation() async {
        let start = ContinuousClock.now

        await FirstToFinish.wait(cap: .milliseconds(100)) {
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                DispatchQueue.global().asyncAfter(deadline: .now() + 3) { done.resume() }
            }
        }

        XCTAssertLessThan(ContinuousClock.now - start, .seconds(1))
    }

    func testWorkThatEndsFirstEndsTheWait() async {
        let start = ContinuousClock.now

        await FirstToFinish.wait(cap: .seconds(5)) {}

        XCTAssertLessThan(ContinuousClock.now - start, .seconds(1))
    }
}
