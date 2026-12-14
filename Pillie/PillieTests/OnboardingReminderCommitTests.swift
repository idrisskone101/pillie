//
//  OnboardingReminderCommitTests.swift
//  PillieTests
//
//  Covers the Reminder Time commit ordering (#196): production sessions showed
//  `UNUserNotificationCenter.add` firing before notification authorization was
//  requested, so iOS rejected every request with code 2003 ("Source is not
//  authorized") and PostHog recorded an error storm during onboarding. The
//  commit must persist the chosen time first, then resolve authorization, and
//  only schedule reminders after a grant.
//
//  Deliberately a plain (non-`@MainActor`) XCTestCase exercising a value type,
//  to avoid the Xcode 27 hosted-XCTest @MainActor deinit crash.
//

import XCTest

@testable import Pillie

final class OnboardingReminderCommitTests: XCTestCase {

  private enum Step: Equatable {
    case save(hour: Int, minute: Int)
    case commitRoutine
    case authorizationRequested
    case schedule
    case permissionRequestedTracked
    case permissionCompletedTracked(granted: Bool)
  }

  func testCommitSavesReminderTimeBeforeRequestingAuthorization() {
    var steps: [Step] = []
    let commit = StubCommit(
      save: { hour, minute in steps.append(.save(hour: hour, minute: minute)) },
      authorize: { completion in
        steps.append(.authorizationRequested)
        completion(true)
      }
    )

    commit.run(hour: 21, minute: 30, completion: {})

    XCTAssertEqual(
      steps,
      [.save(hour: 21, minute: 30), .authorizationRequested],
      "The chosen time must be persisted before iOS authorization is requested, so it survives even if the user abandons the prompt."
    )
  }

  func testGrantedAuthorizationSchedulesRemindersOnlyAfterPermissionResolves() {
    var steps: [Step] = []
    var pendingAuthorization: ((Bool) -> Void)?
    let commit = StubCommit(
      save: { hour, minute in steps.append(.save(hour: hour, minute: minute)) },
      authorize: { completion in
        steps.append(.authorizationRequested)
        pendingAuthorization = completion
      },
      schedule: { steps.append(.schedule) }
    )

    commit.run(hour: 8, minute: 0, completion: {})

    XCTAssertFalse(
      steps.contains(.schedule),
      "No notification may be scheduled while the iOS permission prompt is still unresolved — that is the exact code-2003 error storm from #196."
    )

    pendingAuthorization?(true)

    XCTAssertEqual(
      steps,
      [.save(hour: 8, minute: 0), .authorizationRequested, .schedule],
      "Once the user grants permission, reminders must be scheduled."
    )
  }

  func testDeniedAuthorizationSkipsSchedulingAndStillContinues() {
    var steps: [Step] = []
    var continued = false
    let commit = StubCommit(
      save: { hour, minute in steps.append(.save(hour: hour, minute: minute)) },
      authorize: { completion in
        steps.append(.authorizationRequested)
        completion(false)
      },
      schedule: { steps.append(.schedule) }
    )

    commit.run(hour: 8, minute: 0, completion: { continued = true })

    XCTAssertFalse(
      steps.contains(.schedule),
      "A denial is product state, not an error — nothing may be scheduled, so no code-2003 storm is possible."
    )
    XCTAssertTrue(continued, "Onboarding must continue gracefully after a denial.")
  }

  func testRoutineCommitsWithTheSavedTimeBeforeAuthorizationIsRequested() {
    var steps: [Step] = []
    let commit = StubCommit(
      save: { hour, minute in steps.append(.save(hour: hour, minute: minute)) },
      routine: { steps.append(.commitRoutine) },
      authorize: { completion in
        steps.append(.authorizationRequested)
        completion(true)
      },
      schedule: { steps.append(.schedule) }
    )

    commit.run(hour: 20, minute: 0, completion: {})

    XCTAssertEqual(
      steps,
      [.save(hour: 20, minute: 0), .commitRoutine, .authorizationRequested, .schedule],
      "The pill pick anchors on the saved reminder time (ENG-138), and nothing may schedule before authorization (#196)."
    )
  }

  func testPermissionTelemetryBracketsTheAuthorizationRequest() {
    var steps: [Step] = []
    let commit = StubCommit(
      save: { _, _ in },
      permissionRequested: { steps.append(.permissionRequestedTracked) },
      authorize: { completion in
        steps.append(.authorizationRequested)
        completion(true)
      },
      permissionCompleted: { granted in steps.append(.permissionCompletedTracked(granted: granted)) },
      schedule: { steps.append(.schedule) }
    )

    commit.run(hour: 8, minute: 0, completion: {})

    XCTAssertEqual(
      steps,
      [
        .permissionRequestedTracked,
        .authorizationRequested,
        .permissionCompletedTracked(granted: true),
        .schedule,
      ],
      "The funnel must show notification_permission_requested before any scheduling attempt (#196 acceptance criteria)."
    )
  }
}

/// A commit whose steps do nothing unless a test sets them. A value type, so
/// nothing deallocates under the hosted-XCTest deinit crash.
private struct StubCommit: OnboardingReminderCommit {
  var save: (_ hour: Int, _ minute: Int) -> Void = { _, _ in }
  var routine: () -> Void = {}
  var permissionRequested: () -> Void = {}
  var authorize: (_ completion: @escaping (Bool) -> Void) -> Void = { $0(true) }
  var permissionCompleted: (_ granted: Bool) -> Void = { _ in }
  var schedule: () -> Void = {}

  func saveReminderTime(hour: Int, minute: Int) { save(hour, minute) }
  func commitRoutine() { routine() }
  func trackPermissionRequested() { permissionRequested() }
  func requestAuthorization(completion: @escaping (_ granted: Bool) -> Void) { authorize(completion) }
  func trackPermissionCompleted(granted: Bool) { permissionCompleted(granted) }
  func scheduleReminders() { schedule() }
}
