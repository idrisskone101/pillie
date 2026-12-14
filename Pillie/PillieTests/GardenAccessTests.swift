//
//  GardenAccessTests.swift
//  PillieTests
//
//  Pure values, so `scripts/garden-rules/run.sh` runs this file on Linux.
//

import Testing

@testable import Pillie

struct GardenAccessTests {
    @Test("The switch off is off, open or hidden, with or without Plus")
    func switchOff() {
        #expect(GardenAccess(switchIsOn: false, isHidden: false, hasPlus: true) == .off)
        #expect(GardenAccess(switchIsOn: false, isHidden: true, hasPlus: false) == .off)
    }

    @Test("Hidden is off even with Plus")
    func hidden() {
        #expect(GardenAccess(switchIsOn: true, isHidden: true, hasPlus: true) == .off)
    }

    @Test("No Plus locks a shown garden")
    func noPlus() {
        #expect(GardenAccess(switchIsOn: true, isHidden: false, hasPlus: false) == .locked)
    }

    @Test("Plus opens a shown garden")
    func plus() {
        #expect(GardenAccess(switchIsOn: true, isHidden: false, hasPlus: true) == .open)
    }
}
