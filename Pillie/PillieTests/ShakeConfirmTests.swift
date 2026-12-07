import Foundation
import Testing
import UIKit
@testable import Pillie

struct ShakeProgressTests {
    /// A streak of `before` that today's check-in takes to `after`, with nothing missed in the week.
    private func streak(before: Int, after: Int) -> ShakeStreak {
        let today = Date(timeIntervalSince1970: 0)
        let walk = (0..<after).map { offset in
            StreakWalkDay(date: today.addingTimeInterval(Double(-offset) * 86_400), verdict: .counts, isBeforeReset: false)
        }
        return ShakeStreak(
            before: before,
            week: ShakeWeek(walk: walk, today: today, streak: after, carried: 0, restartsToday: false, isLate: { _ in false })
        )
    }

    @Test func eachShakeLandsHarderAndTheLastIsThePop() {
        let jolts = (1...5).map { ShakeHapticPattern(ShakeProgress(shakes: $0, total: 5)).taps[0] }
        #expect(jolts.map { ($0.intensity * 100).rounded() } == [66, 72, 78, 84, 100])
        #expect(jolts.map(\.sharpness) == [0.4, 0.4, 0.4, 0.4, 0.7])
    }

    @Test func aShakeSettlesBeforeTheNextOneCanLand() {
        let taps = ShakeHapticPattern(ShakeProgress(shakes: 5, total: 5)).taps
        #expect(taps.map(\.time) == [0, 0.045, 0.095, 0.15])
        #expect(taps.map(\.intensity) == [1, 0.55, 0.38, 0.22])
    }

    @Test func keptStreakHeadlinesAcrossFiveShakes() {
        let headlines = (0...5).map { ShakeProgress(shakes: $0, total: 5).headline(streak: streak(before: 11, after: 12)) }
        #expect(headlines == [
            ShakeHeadline(key: "shake.streak.headline.start"),
            ShakeHeadline(key: "shake.streak.headline.keep_going"),
            ShakeHeadline(key: "shake.streak.headline.keep_going"),
            ShakeHeadline(key: "shake.streak.headline.keep_going"),
            ShakeHeadline(key: "shake.streak.headline.almost"),
            ShakeHeadline(key: "shake.streak.days_in_a_row", number: 12),
        ])
    }

    @Test func aFirstDayEndsOnDayOne() {
        let headlines = (0...4).map { ShakeProgress(shakes: $0, total: 4).headline(streak: streak(before: 0, after: 1)) }
        #expect(headlines == [
            ShakeHeadline(key: "today.action.shake"),
            ShakeHeadline(key: "shake.streak.headline.keep_going"),
            ShakeHeadline(key: "shake.streak.headline.keep_going"),
            ShakeHeadline(key: "shake.streak.headline.almost"),
            ShakeHeadline(key: "shake.streak.day_one"),
        ])
    }

    @Test func aStreakTheCheckInDoesNotMoveStillEndsOnItsCount() {
        let unmoved = streak(before: 5, after: 5)
        #expect((0...3).map { ShakeProgress(shakes: $0, total: 4).headline(streak: unmoved) } == [
            ShakeHeadline(key: "today.action.shake"),
            ShakeHeadline(key: "shake.streak.headline.keep_going"),
            ShakeHeadline(key: "shake.streak.headline.keep_going"),
            ShakeHeadline(key: "shake.streak.headline.almost"),
        ])
        #expect(ShakeProgress(shakes: 4, total: 4).headline(streak: unmoved) == ShakeHeadline(key: "shake.streak.days_in_a_row", number: 5))
    }

    @Test func theLastShakeReadsAlmostUntilTheRevealLands() {
        let kept = streak(before: 11, after: 12)
        let done = ShakeProgress(shakes: 5, total: 5)
        #expect(done.shown(revealed: false).headline(streak: kept)
            == ShakeHeadline(key: "shake.streak.headline.almost"))
        #expect(done.shown(revealed: false).halftoneIndex == 2)
        #expect(done.shown(revealed: true).headline(streak: kept) == ShakeHeadline(key: "shake.streak.days_in_a_row", number: 12))
        #expect(done.shown(revealed: true).halftoneIndex == 3)
    }

    @Test func extraShakesStayDone() {
        #expect(ShakeProgress(shakes: 7, total: 4) == ShakeProgress(shakes: 4, total: 4))
        #expect(ShakeProgress(shakes: 7, total: 4).isDone)
    }

    @Test func halftoneBoardDarkensPastTheHalfway() {
        #expect((0...5).map { ShakeProgress(shakes: $0, total: 5).halftoneIndex } == [0, 1, 1, 2, 2, 3])
        #expect((0...4).map { ShakeProgress(shakes: $0, total: 4).halftoneIndex } == [0, 1, 1, 2, 3])
    }
}

struct ShakeClipForActionTests {
    private func action(_ type: PillDay.ActionType, method: ContraceptiveMethod, cycleDay: Int = 5) -> DoseScheduleAction {
        DoseScheduleAction(date: .now, type: type, method: method, cycleDay: cycleDay, cycleLength: 28)
    }

    @Test func eachMethodStateOpensItsOwnWay() {
        #expect(ShakeClip(action: action(.pillActive, method: .pill)) == .pill)
        #expect(ShakeClip(action: action(.pillSugar, method: .pill, cycleDay: 24)) == .sugarPill)
        #expect(ShakeClip(action: action(.patchChange, method: .patch, cycleDay: 1)) == .patchApply)
        #expect(ShakeClip(action: action(.patchChange, method: .patch, cycleDay: 8)) == .patchChange)
        #expect(ShakeClip(action: action(.patchRemove, method: .patch)) == .patchRemove)
        #expect(ShakeClip(action: action(.ringInsert, method: .ring)) == .ringInsert)
        #expect(ShakeClip(action: action(.ringReinsert, method: .ring)) == .ringInsert)
        #expect(ShakeClip(action: action(.ringRemove, method: .ring)) == .ringRemove)
    }

    @Test func daysWithoutAPhysicalStepHaveNoClip() {
        #expect(ShakeClip(action: action(.pillBreak, method: .pill)) == nil)
        #expect(ShakeClip(action: action(.patchBreak, method: .patch)) == nil)
        #expect(ShakeClip(action: action(.ringBreak, method: .ring)) == nil)
    }
}

struct ShakeClipTests {
    @Test(arguments: [
        (ShakeClip.pill, 5),
        (.sugarPill, 5),
        (.patchApply, 5),
        (.patchChange, 5),
        (.patchRemove, 4),
        (.ringInsert, 5),
        (.ringRemove, 4),
    ])
    func eachShakeRestsOnALaterPose(clip: ShakeClip, shakes: Int) {
        #expect(clip.shakeCount == shakes)
        let stops = (0...shakes).map(clip.stop(afterShakes:))
        #expect(zip(stops, stops.dropFirst()).allSatisfy { $0 < $1 })
        #expect(stops.allSatisfy(clip.poses.indices.contains))
        #expect(stops.last == clip.poses.count - 1)
    }

    @Test(arguments: [
        ShakeClip.pill, .sugarPill, .patchApply, .patchChange, .patchRemove, .ringInsert, .ringRemove,
    ])
    func everyPoseHasItsArt(clip: ShakeClip) {
        let names = clip.poses.map(\.shell) + [clip.cutoutImage].compactMap { $0 }
        #expect(names.filter { UIImage(named: $0) == nil } == [])
    }

    @Test(arguments: [
        (ShakeClip.pill, 10),
        (.sugarPill, 10),
        (.patchApply, 17),
        (.patchChange, 17),
        (.patchRemove, 8),
        (.ringInsert, 10),
        (.ringRemove, 8),
    ])
    func tappingThroughFromTheStartPlaysEveryLaterPose(clip: ShakeClip, lastPose: Int) {
        #expect(Array(clip.posesToPlay(from: 0, afterShakes: clip.shakeCount)) == Array(1...lastPose))
    }

    @Test func aShakeMidPlaybackCarriesOnFromThePoseOnScreen() {
        #expect(Array(ShakeClip.pill.posesToPlay(from: 1, afterShakes: 2)) == [2, 3])
        #expect(Array(ShakeClip.pill.posesToPlay(from: 6, afterShakes: 5)) == [7, 8, 9, 10])
        #expect(Array(ShakeClip.patchApply.posesToPlay(from: 2, afterShakes: 2)) == Array(3...11))
    }

    @Test func aShakeBehindThePoseOnScreenPlaysNothing() {
        #expect(ShakeClip.pill.posesToPlay(from: 3, afterShakes: 1).isEmpty)
        #expect(ShakeClip.patchApply.posesToPlay(from: 17, afterShakes: 2).isEmpty)
        #expect(ShakeClip.patchApply.posesToPlay(from: 17, afterShakes: 5).isEmpty)
        #expect(ShakeClip.ringInsert.posesToPlay(from: 4, afterShakes: 1).isEmpty)
    }

    @Test func secondShakeSeatsThePillInTheTornFoil() {
        let clip = ShakeClip.pill
        let seated = clip.poses[clip.stop(afterShakes: 2)]
        #expect(seated.shell == "ShakeLayerBlisterEmpty")
        #expect(seated.cutout != nil)
        #expect(clip.poses[clip.stop(afterShakes: 1)].cutout == nil)
        #expect(clip.cutoutImage == "ShakeLayerPill")
    }

    @Test func sugarPillClipIsThePillClipInGreen() {
        let sugar = ShakeClip.sugarPill
        #expect(sugar.poses.map(\.shell) == [
            "ShakeLayerSugarBlisterSealed", "ShakeLayerSugarBlisterDented", "ShakeLayerSugarBlisterDented",
        ] + Array(repeating: "ShakeLayerBlisterEmpty", count: 8))
        #expect(sugar.cutoutImage == "ShakeLayerSugarPill")
        #expect(sugar.poses.map { $0.squash } == ShakeClip.pill.poses.map { $0.squash })
        #expect(sugar.poses.map { $0.cutout } == ShakeClip.pill.poses.map { $0.cutout })
        #expect(sugar.poses.map { $0.hold } == ShakeClip.pill.poses.map { $0.hold })
        #expect(sugar.stops == ShakeClip.pill.stops)
        #expect(sugar.side == ShakeClip.pill.side)
    }

    @Test func patchChangeOpensOnTheOldPatchThenTheBarePouch() {
        let poses = ShakeClip.patchChange.poses
        #expect(poses[0].shell == "ShakePatchFoldedOnPouch")
        #expect(poses[1].shell == "ShakeLayerPatchPouchSealed")
        #expect(ShakeClip.patchApply.poses[0].shell == "ShakeLayerPatchPouchSealed")
    }

    @Test func ringRemovalOpensOnTheRingItselfAndEndsResealed() {
        let clip = ShakeClip.ringRemove
        #expect(clip.poses[clip.stop(afterShakes: 0)].shell == "ShakeRingFullyOut")
        #expect(clip.poses[clip.stop(afterShakes: 4)].shell == "ShakeRingPouchResealed")
    }

    @Test func eachFrameShakeLandsOnTheNextPhoto() {
        let clip = ShakeClip.patchRemove
        #expect((1...4).map { clip.poses[clip.stop(afterShakes: $0)].shell } == [
            "ShakePatchPeeling", "ShakePatchHalfPeeled", "ShakePatchFolding", "ShakePatchFolded",
        ])
    }
}
