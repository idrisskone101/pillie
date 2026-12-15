//
//  ReviewAskPresenter.swift
//  Pillie
//
//  The one place Pillie calls Apple's `requestReview` on its own (ADR 0010). Home's check-in and
//  the gift's thank-you send a calm moment through `\.reviewAsk`. The ask then waits until the
//  app is in front with nothing over the root for two seconds in a row, so the shake screen's
//  way back or the What's New panel after the gift holds it, and asks for the moment that is
//  due, if one is. A new calm moment starts the wait again. After two minutes without rest it
//  gives up quietly.
//

import StoreKit
import SwiftUI

struct ReviewAskPresenter: ViewModifier {
    @Environment(PillStore.self) private var store
    @Environment(\.requestReview) private var requestReview
    @State private var inbox = ReviewAskInbox()

    private static let rest = Duration.seconds(2)
    private static let giveUp = Duration.seconds(120)

    func body(content: Content) -> some View {
        content
            .environment(\.reviewAsk, ReviewAskAction(inbox: inbox))
            .task(id: inbox.received) {
                guard inbox.received > 0 else { return }
                #if DEBUG
                guard ReviewAskDebug.shared.isArmed else { return }
                ReviewAskDebug.shared.result = "waiting"
                #endif
                guard await Self.screenComesToRest() else {
                    #if DEBUG
                    if !Task.isCancelled { ReviewAskDebug.shared.result = "gave up" }
                    #endif
                    return
                }
                ask()
            }
            #if DEBUG
            .overlay(alignment: .top) { ReviewAskDebugMarker() }
            #endif
    }

    private func ask() {
        let now = PillieClock.now
        var ledger = ReviewAsk.Ledger.load()
        let moment = ReviewAsk.due(ready: ReviewAsk.ready(ledger: ledger, store: store), ledger: ledger, now: now)
        #if DEBUG
        ReviewAskDebug.shared.result = moment?.rawValue ?? "none"
        #endif
        guard let moment else { return }
        requestReview()
        ledger.asked[moment] = now
        ledger.save()
        ProductAnalyticsTelemetry.live.reviewRequested(moment)
    }

    /// True once the app has been in front with nothing presented over the root for `rest` in a
    /// row. False after `giveUp`, or when a new calm moment cancels the wait.
    private static func screenComesToRest() async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + giveUp
        var restingSince: ContinuousClock.Instant?
        while clock.now < deadline {
            let app = UIApplication.shared
            if app.applicationState == .active, !app.rootIsPresenting {
                let since = restingSince ?? clock.now
                if clock.now - since >= rest { return true }
                restingSince = since
            } else {
                restingSince = nil
            }
            do {
                try await Task.sleep(for: .milliseconds(250))
            } catch {
                return false
            }
        }
        return false
    }
}

/// Sends a calm moment to the review ask. Outside a `ReviewAskPresenter` it does nothing.
struct ReviewAskAction: Equatable {
    fileprivate var inbox: ReviewAskInbox?

    func callAsFunction(_ moment: ReviewAsk.CalmMoment) {
        inbox?.receive(moment)
    }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.inbox === rhs.inbox }
}

@Observable
private final class ReviewAskInbox {
    /// Calm moments received. Each one starts the wait for rest again.
    private(set) var received = 0

    func receive(_ moment: ReviewAsk.CalmMoment) {
        if moment == .giftThanked {
            var ledger = ReviewAsk.Ledger.load()
            ledger.giftThanked = true
            ledger.save()
        }
        received += 1
    }
}

extension EnvironmentValues {
    @Entry var reviewAsk = ReviewAskAction()
}

extension View {
    /// Asks for a review at the calm moments sent from inside this view through `\.reviewAsk`.
    func reviewAsk() -> some View {
        modifier(ReviewAskPresenter())
    }
}
