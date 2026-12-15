//
//  ReminderTravelSheet.swift
//  Pillie
//

import SwiftUI

/// The sheet behind Home's time zone strip. It says why the reminder's time changed, and
/// lets her move it back to her old time when that is earlier in the day. A later time is
/// never offered here, so two reminders never end up more than a day apart.
struct ReminderTravelSheet: View {
    let notice: ReminderTravelNotice
    /// Hours between reminders show only for a daily pill.
    let showsHoursApart: Bool
    /// Nil keeps the time the reminder moved to.
    let onDone: (ReminderTimeChange.Time?) -> Void

    @Environment(\.locale) private var locale
    @State private var movesEarlier = false
    @State private var contentHeight: CGFloat = 520

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(PillieTheme.hairlineStrong)
                .frame(width: 36, height: 5)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 10) {
                Text(PillieLocalization.string("home.travel.sheet.title", locale: locale))
                    .font(.pillieExtraBold(30))
                    .pillieTracking(-0.6)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(notice.sheetBody(locale: locale))
                    .font(.pillie(16))
                    .foregroundStyle(PillieTheme.textMuted)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 22)

            if let earlier = notice.earlierOption {
                VStack(spacing: 10) {
                    option(
                        title: notice.stayTitle(locale: locale),
                        line: PillieLocalization.string("home.travel.sheet.stay.line", locale: locale),
                        hoursApart: 24,
                        isOn: !movesEarlier,
                        identifier: "reminderTravel.stay"
                    ) { movesEarlier = false }
                    option(
                        title: notice.earlierTitle(earlier, locale: locale),
                        line: PillieLocalization.string("home.travel.sheet.earlier.line", locale: locale),
                        hoursApart: notice.hoursApartAfterMovingEarlier,
                        isOn: movesEarlier,
                        identifier: "reminderTravel.earlier"
                    ) { movesEarlier = true }
                }
                .padding(.top, 22)
            }

            VStack(alignment: .leading, spacing: 10) {
                if notice.earlierOption != nil {
                    Text(PillieLocalization.string("home.travel.sheet.later_off", locale: locale))
                        .font(.pillie(14))
                        .foregroundStyle(PillieTheme.textMuted)
                }
                Text(PillieLocalization.string("home.travel.sheet.instructions", locale: locale))
                    .font(.pillie(14, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .accessibilityIdentifier("reminderTravel.instructions")
            }
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 18)
            .padding(.horizontal, 4)

            Button {
                onDone(movesEarlier ? notice.earlierOption : nil)
            } label: {
                Text(PillieLocalization.string("home.window.done", locale: locale))
                    .font(.pillie(17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Capsule().fill(PillieTheme.dark))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("reminderTravel.done")
            .padding(.top, 24)
        }
        .padding(.top, 12)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { contentHeight = $0 }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PillieTheme.bg)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reminderTravelSheet")
        .presentationDetents([.height(contentHeight)])
        .presentationCornerRadius(34)
    }

    private func option(
        title: String,
        line: String,
        hoursApart: Int?,
        isOn: Bool,
        identifier: String,
        select: @escaping () -> Void
    ) -> some View {
        Button(action: select) {
            HStack(alignment: .top, spacing: 12) {
                Circle()
                    .strokeBorder(isOn ? PillieTheme.dark : PillieTheme.hairlineStrong, lineWidth: 2)
                    .overlay(Circle().fill(PillieTheme.dark).padding(5).opacity(isOn ? 1 : 0))
                    .frame(width: 22, height: 22)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.pillie(17, weight: .semibold))
                        .foregroundStyle(PillieTheme.textPrimary)
                    Text(line)
                        .font(.pillie(14, weight: .medium))
                        .foregroundStyle(PillieTheme.textMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if showsHoursApart, let hoursApart {
                    Text(ReminderTravelNotice.hoursApart(hoursApart, locale: locale))
                        .font(.pillie(13, weight: .semibold))
                        .foregroundStyle(PillieTheme.doneGreen)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(PillieTheme.sage, in: Capsule())
                }
            }
            .padding(14)
            .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: 22))
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .strokeBorder(isOn ? PillieTheme.dark : PillieTheme.hairline, lineWidth: 2)
            )
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(identifier)
    }
}
