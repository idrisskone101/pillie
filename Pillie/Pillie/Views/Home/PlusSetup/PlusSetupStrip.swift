//
//  PlusSetupStrip.swift
//  Pillie
//
//  ENG-135: the slot's strip during the Reverse Trial until setup is done.
//  A progress ring plus one line of what is left; tapping opens the setup sheet.
//

import SwiftUI

struct PlusSetupStrip: View {
    let progress: PlusSetupProgress
    let onTap: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: onTap) {
            HomeStripRow(title: PillieLocalization.string("plus_setup.strip.title", locale: locale)) {
                PlusSetupRing(
                    completed: progress.completedCount,
                    total: progress.total,
                    label: PillieLocalization.formatted(
                        "plus_setup.strip.progress",
                        locale: locale,
                        arguments: Int64(progress.completedCount),
                        Int64(progress.total)
                    )
                )
            } line: {
                HomeStripLine(text: PillieLocalization.string("plus_setup.strip.subtitle", locale: locale))
            } action: {
                PillieIcon(.chevronRight, tone: .muted, size: 18)
                    .frame(width: 8)
            }
            .homeStripSurface()
            .contentShape(RoundedRectangle(cornerRadius: HomeStripStyle.radius))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PillieLocalization.formatted(
            "plus_setup.strip.accessibility",
            locale: locale,
            arguments: Int64(progress.completedCount),
            Int64(progress.total)
        ))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("plusSetupStrip")
    }
}

private struct PlusSetupRing: View {
    let completed: Int
    let total: Int
    let label: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(PillieTheme.coralLight, lineWidth: 5)
            Circle()
                .trim(from: 0, to: total > 0 ? CGFloat(completed) / CGFloat(total) : 0)
                .stroke(PillieTheme.coral, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.4), value: completed)
            Text(label)
                .font(.pillie(12, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .monospacedDigit()
        }
        .padding(4)
        .frame(width: 44, height: 44)
    }
}

#Preview {
    PlusSetupStrip(progress: PlusSetupProgress(completed: [.reminders]), onTap: {})
        .padding()
        .background(PillieTheme.bg)
}
