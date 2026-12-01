//
//  TabCapsuleLayoutTests.swift
//  PillieTests
//

import XCTest
@testable import Pillie

final class TabCapsuleLayoutTests: XCTestCase {
    func testThreeTabsMakeThePaperCapsule() {
        let layout = TabCapsuleLayout(tabCount: 3, isRightToLeft: false)

        XCTAssertEqual(layout.capsuleSize, CGSize(width: 206, height: 62))
        XCTAssertEqual(TabCapsuleLayout.barHeight, 95)
        XCTAssertEqual(layout.tabFrame(at: 0), CGRect(x: 7, y: 7, width: 60, height: 48))
        XCTAssertEqual(layout.tabFrame(at: 1), CGRect(x: 73, y: 7, width: 60, height: 48))
        XCTAssertEqual(layout.tabFrame(at: 2), CGRect(x: 139, y: 7, width: 60, height: 48))
    }

    func testRightToLeftCountsSlotsFromTheTrailingEdge() {
        let layout = TabCapsuleLayout(tabCount: 3, isRightToLeft: true)

        XCTAssertEqual(layout.tabFrame(at: 0).minX, 139)
        XCTAssertEqual(layout.tabFrame(at: 1).minX, 73)
        XCTAssertEqual(layout.tabFrame(at: 2).minX, 7)
    }

    func testCapsuleWidensEightForOneTabAndTwelveForTwo() {
        XCTAssertEqual(TabCapsuleLayout.breath(steps: 0), 0)
        XCTAssertEqual(TabCapsuleLayout.breath(steps: 1), 8)
        XCTAssertEqual(TabCapsuleLayout.breath(steps: 2), 12)
    }
}
