import SwiftUI

struct CounterView: View {
    @State private var draft: String

    init(seed: Int) {
        _draft = State(initialValue: String(seed))
    }

    var body: some View { Text(draft) }
}
