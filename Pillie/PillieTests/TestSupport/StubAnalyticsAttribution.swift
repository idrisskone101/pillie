//
//  StubAnalyticsAttribution.swift
//  PillieTests
//

@testable import Pillie

/// Fixed attribution, so a payload never depends on the simulator's defaults.
struct StubAnalyticsAttribution: AnalyticsAttribution {
    var acquisitionSource: AcquisitionSource?
    var trialTermsCohort: TrialTermsCohort?
    var recentWinbackOpen: WinbackOpen?
}
