//
//  FirstToFinish.swift
//  Pillie
//

import Foundation

/// Waits for `work` or for `cap`, whichever ends first.
///
/// A task group cannot do this for work that ignores cancellation, such as a network
/// call wrapped in a continuation: the group only returns once every child has ended,
/// so the cap never applies. Here `work` runs on, unwatched, after the cap.
enum FirstToFinish {
    static func wait(cap: Duration, for work: @escaping @Sendable () async -> Void) async {
        let (finished, signal) = AsyncStream<Void>.makeStream()
        Task {
            await work()
            signal.yield()
        }
        let timer = Task {
            try? await Task.sleep(for: cap)
            signal.yield()
        }
        for await _ in finished { break }
        timer.cancel()
    }
}
