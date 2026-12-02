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

    func testAFingerSelectsTheNearestTab() {
        let layout = TabCapsuleLayout(tabCount: 3, isRightToLeft: false)

        XCTAssertEqual(layout.nearestTab(toX: -40), 0)
        XCTAssertEqual(layout.nearestTab(toX: 69), 0)
        XCTAssertEqual(layout.nearestTab(toX: 71), 1)
        XCTAssertEqual(layout.nearestTab(toX: 137), 2)
        XCTAssertEqual(layout.nearestTab(toX: 400), 2)
    }

    func testRightToLeftSelectsTheMirroredTab() {
        let layout = TabCapsuleLayout(tabCount: 3, isRightToLeft: true)

        XCTAssertEqual(layout.nearestTab(toX: 20), 2)
        XCTAssertEqual(layout.nearestTab(toX: 103), 1)
        XCTAssertEqual(layout.nearestTab(toX: 190), 0)
    }

    func testAHeldPillStaysBetweenTheEndSlots() {
        for rightToLeft in [false, true] {
            let layout = TabCapsuleLayout(tabCount: 3, isRightToLeft: rightToLeft)

            XCTAssertEqual(layout.pillCenter(under: -40), 37)
            XCTAssertEqual(layout.pillCenter(under: 90), 90)
            XCTAssertEqual(layout.pillCenter(under: 400), 169)
        }
    }

    func testCapsuleWidensEightForOneTabAndTwelveForTwo() {
        XCTAssertEqual(TabCapsuleLayout.breath(steps: 0), 0)
        XCTAssertEqual(TabCapsuleLayout.breath(steps: 1), 8)
        XCTAssertEqual(TabCapsuleLayout.breath(steps: 2), 12)
    }
}
