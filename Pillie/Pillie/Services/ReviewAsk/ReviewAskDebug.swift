//
//  ReviewAskDebug.swift
//  Pillie
//

#if DEBUG
import SwiftUI

/// QA for the review ask. Debug builds ask only after `pillie://debug/review-ask` or the
/// Developer menu armed them, until the next launch, so the flows that check in on Home never
/// meet Apple's sheet. While armed, a marker no one sees tells a flow what the last calm moment
/// did: `waiting`, a moment's name, `none`, or `gave up`.
@Observable
final class ReviewAskDebug {
    static let shared = ReviewAskDebug()

    private(set) var isArmed = false
    var result = "armed"

    /// `pillie://debug/review-ask?asked=early_streak:13,first_seed:3&thanked=1&streak=2&plus=1`
    /// arms the ask and writes its ledger: which moments asked how many days ago, and whether the
    /// gift's thank-you closed. `streak=N` also lands on Home as an onboarded pill user with N
    /// days taken before today and today due, with Plus only for `plus=1`.
    static func apply(_ url: URL, store: PillStore) {
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { query.first { $0.name == name }?.value }
        var ledger = ReviewAsk.Ledger(giftThanked: value("thanked") == "1")
        for pair in (value("asked") ?? "").split(separator: ",") {
            let parts = pair.split(separator: ":")
            guard parts.count == 2,
                  let moment = ReviewAsk.Moment(rawValue: String(parts[0])),
                  let days = Double(parts[1])
            else { continue }
            ledger.asked[moment] = PillieClock.now.addingTimeInterval(-days * 86_400)
        }
        arm(with: ledger)
        if let streak = value("streak").flatMap(Int.init) {
            DebugQA.applyReviewAsk(streak: streak, plus: value("plus") == "1", store: store)
        }
    }

    /// Arms the ask with `ledger`, by default one that has asked nothing.
    static func arm(with ledger: ReviewAsk.Ledger = .init()) {
        ledger.save()
        shared.isArmed = true
        shared.result = "armed"
    }
}

/// Clear text for the accessibility tree only, so screenshots stay clean.
struct ReviewAskDebugMarker: View {
    var body: some View {
        let debug = ReviewAskDebug.shared
        if debug.isArmed {
            Text(verbatim: "Review ask: \(debug.result)")
                .font(.caption2)
                .foregroundStyle(.clear)
                .allowsHitTesting(false)
                .accessibilityIdentifier("reviewAskDebug")
        }
    }
}
#endif
