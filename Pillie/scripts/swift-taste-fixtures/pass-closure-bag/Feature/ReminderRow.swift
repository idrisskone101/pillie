import SwiftUI

struct ReminderRow: View {
    let title: String
    let onTap: () -> Void
    let onDelete: () -> Void
    let onEdit: () -> Void

    var body: some View { Text(title) }
}

struct ReminderSorter {
    let compare: (String, String) -> Bool
    let limit: Int
}
