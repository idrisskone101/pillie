import SwiftUI

struct CounterView: View {
    @State private var count: Int

    init(count: Int) {
        _count = State(initialValue: count)
    }

    var body: some View { Text("\(count)") }
}
