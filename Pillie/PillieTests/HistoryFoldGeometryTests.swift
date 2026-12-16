#if DEBUG
import CoreGraphics
import Testing

@testable import Pillie

/// The ENG-251 fold numbers for the five-week November on the boards, where the
/// week of the 17th (the third row) stays.
struct HistoryFoldGeometryTests {
    private let november = HistoryFoldGeometry(weekCount: 5, stayIndex: 2)

    @Test func dayCardTravels54PointsForEveryWeekButOne() {
        #expect(november.travel == 216)
        #expect(HistoryFoldGeometry(weekCount: 4, stayIndex: 0).travel == 162)
        #expect(HistoryFoldGeometry(weekCount: 6, stayIndex: 5).travel == 270)
    }

    @Test func weekRowsRise54PointsForEveryWeekAboveTheOneThatStays() {
        #expect(november.weeksLift == 108)
        #expect(HistoryFoldGeometry(weekCount: 5, stayIndex: 0).weeksLift == 0)
        #expect(HistoryFoldGeometry(weekCount: 6, stayIndex: 5).weeksLift == 270)
    }

    @Test func viewportClosesFromTheMonthToOneRow() {
        #expect(november.viewportHeight(at: 0) == 260)
        #expect(november.viewportHeight(at: 0.5) == 152)
        #expect(november.viewportHeight(at: 1) == 44)
        #expect(november.viewportHeight(at: 1.4) == 44)
        #expect(november.viewportHeight(at: -0.2) == 260)
    }

    @Test func weeksBelowFadeBetween5And40Percent() {
        #expect(HistoryFoldGeometry.weeksBelowOpacity(at: 0) == 1)
        #expect(HistoryFoldGeometry.weeksBelowOpacity(at: 0.05) == 1)
        #expect(abs(HistoryFoldGeometry.weeksBelowOpacity(at: 0.225) - 0.5) < 0.0001)
        #expect(HistoryFoldGeometry.weeksBelowOpacity(at: 0.4) == 0)
        #expect(HistoryFoldGeometry.weeksBelowOpacity(at: 1) == 0)
    }

    @Test func dayListFadesInBetween15And65Percent() {
        #expect(HistoryFoldGeometry.listOpacity(at: 0.15) == 0)
        #expect(abs(HistoryFoldGeometry.listOpacity(at: 0.4) - 0.5) < 0.0001)
        #expect(HistoryFoldGeometry.listOpacity(at: 0.65) == 1)
        #expect(HistoryFoldGeometry.listOpacity(at: 1) == 1)
    }

    @Test func aSlowReleaseSettlesToTheNearerState() {
        #expect(HistoryFoldRelease.settlesFolded(progress: 0.6, upwardVelocity: 0))
        #expect(!HistoryFoldRelease.settlesFolded(progress: 0.4, upwardVelocity: 0))
        #expect(HistoryFoldRelease.settlesFolded(progress: 0.6, upwardVelocity: -400))
        #expect(!HistoryFoldRelease.settlesFolded(progress: 0.4, upwardVelocity: 400))
    }

    @Test func aFlickFasterThan500PointsASecondDecidesTheDirection() {
        #expect(HistoryFoldRelease.settlesFolded(progress: 0.1, upwardVelocity: 501))
        #expect(!HistoryFoldRelease.settlesFolded(progress: 0.9, upwardVelocity: -501))
        #expect(!HistoryFoldRelease.settlesFolded(progress: 0.1, upwardVelocity: 500))
    }
}
#endif
