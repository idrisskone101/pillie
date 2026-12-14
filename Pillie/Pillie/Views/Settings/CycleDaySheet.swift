//
//  CycleDaySheet.swift
//  Pillie
//

import SwiftUI

/// Settings > Cycle day for the pill (Paper, A2 · Settings sub-screens): one
/// week of the pack as the Home blisters. Tap the pill you are on, swipe for
/// another week, Save applies it. Closing without Save changes nothing.
struct CycleDaySheet: View {
    let store: PillStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    /// 0-based day index. nil until the person taps: the pack's current day.
    @State private var picked: Int?
    /// nil follows the week of the picked day.
    @State private var chosenWeek: Int?
    @State private var weekForward = true
    @State private var height: CGFloat = 500
    @Namespace private var ring

    private let settingsFeedback = SettingsInteractionFeedback()

    private var regimen: PackRegimen { store.pack.regimen }

    private var selected: Int {
        min(max(picked ?? store.currentDayIndex, 0), regimen.totalDays - 1)
    }

    private var week: Int {
        min(chosenWeek ?? selected / PackCardLayout.daysPerWeek, regimen.weekCount - 1)
    }

    var body: some View {
        // The content keeps its ideal height, which sizes the detent. It only
        // scrolls at the accessibility sizes, where the sheet opens large.
        ScrollView(.vertical) {
            content
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .presentationDetents([dynamicTypeSize.isAccessibilitySize ? .large : .height(height)])
        .presentationDragIndicator(.hidden)
        .presentationBackground(PillieTheme.bg)
    }

    private var content: some View {
        VStack(spacing: 14) {
            Capsule()
                .fill(PillieTheme.hairline)
                .frame(width: 36, height: 5)

            Text(PillieLocalization.string("settings.cycle_day.title", locale: locale))
                .font(.pillie(15, weight: .semibold))
                .foregroundStyle(PillieTheme.textMuted)
                .padding(.top, 18)
                .accessibilityAddTraits(.isHeader)

            title
                .padding(.top, 6)

            weekCard

            if regimen.weekCount > 1 {
                weekIndicator
                    .padding(.top, 12)
            }

            // The swipe hint carries the history note's two sentences after its own.
            Text(PillieLocalization.string(
                regimen.weekCount > 1 ? "settings.cycle_day.swipe_hint" : "settings.cycle_day.history_note",
                locale: locale
            ))
            .font(.pillie(14))
            .foregroundStyle(PillieTheme.textMuted)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)

            Button(action: save) {
                Text(PillieLocalization.string("global.action.save", locale: locale))
                    .font(.pillie(17, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(PillieTheme.textPrimary, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(SettingsPressStyle())
            .accessibilityIdentifier("cycleDaySave")
        }
        .padding(.top, 12)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
    }

    // MARK: Title

    private var title: some View {
        let day = regimen.day(atIndex: selected)
        let (key, number, total): (String, Int, Int) = switch day.kind {
        case .active: ("pack_card.tile.pill", day.number, regimen.totalDays)
        case .sugarPill: ("pack_card.tile.sugar_pill", day.number - regimen.activeDays, regimen.breakDays)
        case .noPill: ("pack_card.tile.break_day", day.number - regimen.activeDays, regimen.breakDays)
        }
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(PillieLocalization.formatted(key, locale: locale, arguments: number))
                .font(.pillieExtraBold(46))
                .pillieTracking(-0.92)
                .foregroundStyle(PillieTheme.textPrimary)
                .contentTransition(.numericText(value: Double(number)))
            Text(PillieLocalization.formatted("settings.cycle_day.of_total", locale: locale, arguments: Int64(total)))
                .font(.pillie(20, weight: .semibold))
                .foregroundStyle(PillieTheme.textMuted)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cycleDayTitle")
    }

    // MARK: Week

    private var weekCard: some View {
        VStack(spacing: 10) {
            weekdayRow
                .padding(.bottom, 2)
            ZStack {
                tileRow(week: week)
                    .id(week)
                    // Leading and trailing already follow the layout direction.
                    .transition(accessibilityReduceMotion ? .opacity : .push(from: weekForward ? .trailing : .leading))
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 12)
        .background(Self.surface.fill)
        // The card is the clip for a sliding week. A clip on the row itself cut
        // the ring and the hand badge, which sit outside their tile.
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        // The Home due card's blisters: round, cut into the coral.
        .environment(\.packCardSurface, Self.surface)
        .contentShape(Rectangle())
        .simultaneousGesture(weekSwipe, including: regimen.weekCount > 1 ? .all : .subviews)
        .accessibilityElement(children: .contain)
        .accessibilityScrollAction { edge in
            switch edge {
            case .leading: step(layoutDirection == .leftToRight ? -1 : 1)
            case .trailing: step(layoutDirection == .leftToRight ? 1 : -1)
            default: break
            }
        }
        .accessibilityIdentifier("cycleDayWeek")
    }

    /// The selected pill is taken today, so its column is today's weekday.
    private var weekdayRow: some View {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let symbols = calendar.shortStandaloneWeekdaySymbols
        let todayWeekday = Calendar.current.component(.weekday, from: store.today)
        let selectedColumn = selected % PackCardLayout.daysPerWeek
        return HStack(spacing: 0) {
            ForEach(0..<PackCardLayout.daysPerWeek, id: \.self) { column in
                let weekday = ((todayWeekday - 1 + column - selectedColumn) % 7 + 7) % 7
                let isToday = column == selectedColumn
                Text(symbols[weekday].uppercased(with: locale))
                    .font(.pillie(11, weight: isToday ? .bold : .semibold))
                    .pillieTracking(11 * 0.06)
                    .foregroundStyle(isToday ? Self.palette.weekdayToday : Self.palette.weekday)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: Self.tileSide)
                    .contentTransition(.opacity)
                if column < PackCardLayout.daysPerWeek - 1 { Spacer(minLength: 0) }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityHidden(true)
    }

    private static let tileSide: CGFloat = 40
    private static let palette = PackCardPalette()
    private static let surface = PackCardSurface(fill: PillieTheme.coral, shadow: .clear, palette: palette)

    private func tileRow(week: Int) -> some View {
        let start = week * PackCardLayout.daysPerWeek
        return HStack(spacing: 0) {
            ForEach(0..<PackCardLayout.daysPerWeek, id: \.self) { column in
                let index = start + column
                if index < regimen.totalDays {
                    tile(at: index)
                } else {
                    Color.clear.frame(width: Self.tileSide, height: Self.tileSide)
                }
                if column < PackCardLayout.daysPerWeek - 1 { Spacer(minLength: 0) }
            }
        }
        // Room for the ring and the hand badge, which sit outside the tile.
        .padding(.vertical, 4)
    }

    private func tile(at index: Int) -> some View {
        let day = regimen.day(atIndex: index)
        let isSelected = index == selected
        return Button {
            pick(index)
        } label: {
            PackTile(kind: day.kind, state: index < selected ? .popped : .sealed, isCrunching: false)
                .scaleEffect(Self.tileSide / PackTile.designSide(a2: true))
                .frame(width: Self.tileSide, height: Self.tileSide)
                .overlay {
                    if isSelected {
                        // The ring is the one thing that travels; Reduce Motion fades it instead.
                        if accessibilityReduceMotion {
                            selectionRing.transition(.opacity)
                        } else {
                            selectionRing.matchedGeometryEffect(id: "ring", in: ring)
                        }
                    }
                }
                .contentShape(Rectangle().inset(by: -2))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel(for: day))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("cycleDayTile.\(day.number)")
    }

    private var selectionRing: some View {
        Circle()
            .strokeBorder(Self.palette.todayRing, lineWidth: 2.5)
            .frame(width: 46, height: 46)
            .overlay {
                Circle()
                    .fill(PillieTheme.textPrimary)
                    .overlay(Circle().strokeBorder(PillieTheme.coral, lineWidth: 2))
                    .overlay(PillieIcon(.tapHand, tone: .white, size: 12).dynamicTypeSize(.large))
                    .frame(width: 22, height: 22)
                    .frame(width: 56, height: 56, alignment: .bottomTrailing)
            }
            .allowsHitTesting(false)
    }

    private var weekIndicator: some View {
        Group {
            if regimen.weekCount <= Self.maxDots {
                HStack(spacing: 6) {
                    ForEach(0..<regimen.weekCount, id: \.self) { index in
                        Capsule()
                            .fill(index == week ? PillieTheme.textPrimary : Self.dotFill)
                            .frame(width: index == week ? 18 : 6, height: 6)
                    }
                }
            } else {
                Text(PillieLocalization.formatted(
                    "pack_card.pager.week_single",
                    locale: locale,
                    arguments: Int64(week + 1), Int64(regimen.weekCount)
                ))
                .font(.pillie(13, weight: .semibold))
                .foregroundStyle(PillieTheme.textMuted)
                .monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PillieLocalization.formatted(
            "pack_card.pager.week_single",
            locale: locale,
            arguments: Int64(week + 1), Int64(regimen.weekCount)
        ))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(1)
            case .decrement: step(-1)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("cycleDayWeekIndicator")
    }

    /// A 53-week pack would overflow a row of dots; past this it reads "Week 3 of 53".
    private static let maxDots = 12
    private static let dotFill = Color(hex: "D6D3D1")

    // MARK: Actions

    private var weekSwipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                let dx = value.translation.width
                guard abs(dx) > 40, abs(dx) > abs(value.translation.height) else { return }
                let towardsEnd = (dx < 0) == (layoutDirection == .leftToRight)
                step(towardsEnd ? 1 : -1)
            }
    }

    private func step(_ delta: Int) {
        let target = min(max(week + delta, 0), regimen.weekCount - 1)
        guard target != week else { return }
        settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
        #if DEBUG
        HapticTrace.note("cycleDayWeek \(target + 1)")
        #endif
        weekForward = delta > 0
        withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
            chosenWeek = target
        }
    }

    private func pick(_ index: Int) {
        guard index != selected else { return }
        settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
        withAnimation(PillieMotion.animation(for: .commitSpring, accessibilityReduceMotion: accessibilityReduceMotion)) {
            picked = index
            chosenWeek = week
        }
    }

    private func save() {
        settingsFeedback.commitScheduleSave(accessibilityReduceMotion: accessibilityReduceMotion)
        store.updateCycleDay(selected + 1)
        ProductAnalyticsTelemetry.live.cycleDaySaved()
        StreakChangeReport.record(store, reason: .packChange)
        dismiss()
    }

    private func accessibilityLabel(for day: PackDay) -> String {
        switch day.kind {
        case .active:
            PillieLocalization.formatted("pack_card.tile.pill", locale: locale, arguments: day.number)
        case .sugarPill:
            PillieLocalization.formatted("pack_card.tile.sugar_pill", locale: locale, arguments: day.number)
        case .noPill:
            PillieLocalization.formatted("pack_card.tile.break_day", locale: locale, arguments: day.number - regimen.activeDays)
        }
    }
}
