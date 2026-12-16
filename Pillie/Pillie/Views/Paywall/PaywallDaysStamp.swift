//
//  PaywallDaysStamp.swift
//  Pillie
//

import SwiftUI

/// A tilted coral tile with a number of days, and handwriting that finishes the sentence.
struct PaywallDaysStamp: View {
    let days: String
    let stamp: String
    let alignment: VerticalAlignment
    /// For a board with little height to spare.
    var isCompact = false

    private var side: CGFloat { isCompact ? 56 : 72 }

    var body: some View {
        HStack(alignment: alignment, spacing: 16) {
            // Square at default size; large text widens it with its digits.
            Text(days)
                .font(.pillie(isCompact ? 32 : 40, weight: .black))
                .tracking(-0.8)
                .foregroundStyle(PillieTheme.dark)
                .fixedSize()
                .padding(.horizontal, 10)
                .frame(minWidth: side, minHeight: side)
                .background(PillieTheme.coral, in: RoundedRectangle(cornerRadius: isCompact ? 22 : 28))
                .rotationEffect(.degrees(-6))

            Text(stamp)
                .font(.pillieHandwriting(size: 28, for: stamp))
                .foregroundStyle(PillieTheme.dark)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, alignment == .bottom ? 4 : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}
