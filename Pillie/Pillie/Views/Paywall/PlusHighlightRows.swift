//
//  PlusHighlightRows.swift
//  Pillie
//

import SwiftUI

/// What Plus gives, above the plans: one tinted row per highlight.
struct PlusHighlightRows: View {
    let rows: [PlusHighlightRow]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(rows, id: \.highlight) { row in
                HStack(spacing: 12) {
                    PillieIcon(row.highlight.icon, tone: .ink, size: 16)
                        .padding(8)
                        .background(.white, in: Circle())
                        // The label needs the width more than the icon does.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

                    Text(row.label)
                        .font(.pillie(15, weight: .bold))
                        .foregroundStyle(PillieTheme.dark)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 6)
                .padding(.leading, 6)
                .padding(.trailing, 16)
                // A capsule at one line; a taller capsule would cut into wrapped text.
                .background(row.highlight.tint, in: RoundedRectangle(cornerRadius: 22))
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("paywallPlusRows")
    }
}
