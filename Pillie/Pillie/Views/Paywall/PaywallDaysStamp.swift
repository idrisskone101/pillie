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

    var body: some View {
        HStack(alignment: alignment, spacing: 16) {
            // 72 square at default size; large text widens it with its digits.
            Text(days)
                .font(.pillie(40, weight: .black))
                .tracking(-0.8)
                .foregroundStyle(PillieTheme.dark)
                .fixedSize()
                .padding(.horizontal, 10)
                .frame(minWidth: 72, minHeight: 72)
                .background(PillieTheme.coral, in: RoundedRectangle(cornerRadius: 28))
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
