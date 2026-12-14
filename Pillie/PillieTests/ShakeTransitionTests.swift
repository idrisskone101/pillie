#if DEBUG
import CoreGraphics
import SwiftUI
import Testing

@testable import Pillie

struct ShakeTransitionTests {
    @Test func theCardHoldsItsDuePillOnlyWhileTheCoverIsUp() {
        #expect(ShakeStage.covered.holdsTodayLog)
        #expect(!ShakeStage.idle.holdsTodayLog)
        #expect(!ShakeStage.landed.holdsTodayLog)
        #expect(!ShakeStage.returning.holdsTodayLog)
        #expect(!ShakeStage.washing.holdsTodayLog)
    }

    @Test func theTakenCardStaysCoralFromLandingUntilTheWashEnds() {
        #expect(!ShakeStage.idle.keepsCoral)
        #expect(!ShakeStage.covered.keepsCoral)
        #expect(ShakeStage.landed.keepsCoral)
        #expect(ShakeStage.returning.keepsCoral)
        #expect(ShakeStage.washing.keepsCoral)
    }

    @Test func theWayBackRunsOnTheSpecClock() {
        // Ring at 240 ms, wash from 260 to 710 ms after the cover starts back.
        #expect(ShakeStage.returning.next?.stage == .washing)
        #expect(ShakeStage.returning.next?.after == .milliseconds(240))
        #expect(ShakeStage.washing.next?.stage == .idle)
        #expect(ShakeStage.washing.next?.after == .milliseconds(470))
        #expect(ShakeStage.idle.next == nil)
        #expect(ShakeStage.covered.next == nil)
        #expect(ShakeStage.landed.next == nil)
    }

    @Test func slotAndColourChangesWaitWhileTheShakeScreenIsInPlay() {
        #expect(!ShakeStage.idle.isActive)
        for stage in [ShakeStage.covered, .landed, .returning, .washing] {
            #expect(stage.isActive)
        }
    }

    @Test func theWashStartsAtTheRingAndEndsAtTheFarCorner() {
        // The board's card: 350 x 359, pill at 129, 233 in the card, far corner 321 away (the board rounds up to 330).
        let card = CGRect(x: 0, y: 0, width: 350, height: 359)
        let pill = CGPoint(x: 129, y: 233)
        #expect(PackCardWashShape.radius(spread: 0, from: 23, center: pill, in: card) == 23)
        let full = PackCardWashShape.radius(spread: 1, from: 23, center: pill, in: card)
        #expect(abs(full - 321.14) < 0.01)
        let half = PackCardWashShape.radius(spread: 0.5, from: 23, center: pill, in: card)
        #expect(abs(half - (23 + full) / 2) < 0.001)
    }

    @Test func theSurfaceRestsOnTheCardAndSqueezesIntoTheCircle() {
        let card = CGRect(x: 20, y: 244, width: 350, height: 416)
        let circle = CGRect(x: 28, y: 232, width: 334, height: 334)
        let closed = ShakeSurfaceShape.resting(on: card, grown: false, circle: circle)
        #expect(closed.frame == card)
        #expect(closed.radius == 28)
        let open = ShakeSurfaceShape.resting(on: card, grown: true, circle: circle)
        #expect(open.frame == circle)
        #expect(open.radius == 167)
        let calm = ShakeSurfaceShape.resting(on: nil, grown: false, circle: circle)
        #expect(calm.frame == circle)
    }

    @Test func thePageCoversTheScreenAndLeavesTheSurfaceOpen() {
        let screen = CGRect(x: 0, y: 0, width: 390, height: 844)
        let circle = CGRect(x: 28, y: 232, width: 334, height: 334)
        let page = ShakeSurfaceShape.resting(on: nil, grown: true, circle: circle, isPage: true).path(in: screen)
        #expect(page.contains(CGPoint(x: 10, y: 10), eoFill: true))
        #expect(page.contains(CGPoint(x: -10, y: 850), eoFill: true))
        #expect(!page.contains(CGPoint(x: 195, y: 399), eoFill: true))
        #expect(page.contains(CGPoint(x: 30, y: 234), eoFill: true), "outside the circle's round edge")
    }

    @Test func aLandingPillIsPoppedWithItsRingStillToCome() {
        let target: [PackTileState] = [.popped, .logged, .sealed]
        #expect(PackPopSequence.landed(target, today: 1) == [.popped, .popped, .sealed])
        #expect(PackPopSequence.landed(target, today: 2) == target)
        #expect(PackPopSequence.landed(target, today: nil) == target)
    }
}
#endif
