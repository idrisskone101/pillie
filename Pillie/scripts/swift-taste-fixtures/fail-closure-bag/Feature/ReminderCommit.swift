import Foundation

struct ReminderCommit {
    let load: () -> [String]
    let save: ([String]) -> Void
    let schedule: (Date) async -> Bool
}
