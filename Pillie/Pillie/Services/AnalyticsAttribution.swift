//
//  AnalyticsAttribution.swift
//  Pillie
//

import Foundation

/// Where this install came from, read fresh for each event that carries it.
protocol AnalyticsAttribution {
  var acquisitionSource: AcquisitionSource? { get }
  var trialTermsCohort: TrialTermsCohort? { get }
  var recentWinbackOpen: WinbackOpen? { get }
}

struct LiveAnalyticsAttribution: AnalyticsAttribution {
  var acquisitionSource: AcquisitionSource? {
    AcquisitionSource(
      rawValue: UserDefaults.standard.string(forKey: PillStore.acquisitionSourceKey) ?? "")
  }

  var trialTermsCohort: TrialTermsCohort? {
    SubscriptionManager.shared.trialTermsCohort
  }

  // The test host shares the simulator's defaults, where a QA tap would
  // otherwise leak into exact-payload assertions.
  var recentWinbackOpen: WinbackOpen? {
    ProcessRuntime.isRunningTests ? nil : WinbackOpen.recent()
  }
}
