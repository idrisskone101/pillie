//
//  PackCard.swift
//  Pillie
//

import SwiftUI

/// Callers change `todayIndex` / `marks` and the card plays the pop cascade. Haptics are the caller's.
struct PackCard<Header: View, Footer: View>: View {
    let regimen: PackRegimen
    /// Calendar weekday (1 = Sunday) of day index 0. nil while the start day is unknown,
    /// which keeps the weekday row's space but shows no names.
    let dayOneWeekday: Int?
    let todayIndex: Int?
    let marks: [Int: PackTileMark]
    let onSelectDay: ((Int) -> Void)?
    let logArrival: PackCardLogArrival
    let header: Header
    /// Under the pack. With `packCardFooterCeiling` set it rides up inside the card
    /// to stay above the tab capsule while the card runs past it (ENG-253).
    let footer: Footer

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.locale) private var locale
    @Environment(\.packCardSurface) private var surface
    @Environment(\.packCardFooterCeiling) private var footerCeiling
    @Environment(\.packCardTodaySpot) private var todaySpot

    /// What the tiles show right now. nil until the first render settles on the inputs.
    @State private var displayed: [PackTileState]?
    @State private var crunching: Set<Int> = []
    /// nil follows today's page.
    @State private var chosenPage: Int?
    @State private var pageForward = true
    @State private var gridWidth: CGFloat = 330
    /// How far the footer may ride: from its place up to the top of the pack.
    @State private var footerRideLimit: CGFloat = 0
    @State private var rideTop: CGFloat = 0

    init(
        regimen: PackRegimen,
        dayOneWeekday: Int?,
        todayIndex: Int?,
        marks: [Int: PackTileMark] = [:],
        onSelectDay: ((Int) -> Void)? = nil,
        logArrival: PackCardLogArrival = .pops,
        @ViewBuilder header: () -> Header,
        @ViewBuilder footer: () -> Footer
    ) {
        self.regimen = regimen
        self.dayOneWeekday = dayOneWeekday
        self.todayIndex = todayIndex
        self.marks = marks
        self.onSelectDay = onSelectDay
        self.logArrival = logArrival
        self.header = header()
        self.footer = footer()
    }

    private var hasFooter: Bool { Footer.self != EmptyView.self }

    private var palette: PackCardPalette? { surface.palette }

    private var flagIndex: Int? {
        onSelectDay != nil ? todayIndex : nil
    }

    private var layout: PackCardLayout {
        PackCardLayout(regimen: regimen, todayIndex: todayIndex, marks: marks)
    }

    private var viewedPage: Int {
        min(chosenPage ?? layout.todayPage, layout.pageCount - 1)
    }

    private var tileScale: CGFloat {
        tileSide / PackTile.designSide(a2: palette != nil)
    }

    private var tileSide: CGFloat {
        let columns = CGFloat(PackCardLayout.daysPerWeek)
        return (gridWidth - Self.columnGap * (columns - 1)) / columns
    }

    private var pageHeight: CGFloat {
        let rows = CGFloat(PackCardLayout.weeksPerPage)
        return tileSide * rows + rowGap * (rows - 1)
    }

    private static var columnGap: CGFloat { 6 }
    /// The A2 card spaces its rows like its other parts, 10 apart.
    private var rowGap: CGFloat { palette == nil ? 7 : 10 }
    private static var coordinateSpace: String { "packCard" }

    var body: some View {
        let layout = layout
        VStack(spacing: rowGap) {
            header
                .padding(.top, 2)
                .padding(.horizontal, 2)
                .padding(.bottom, 10)

            if layout.showsPager {
                PackCardPager(
                    palette: palette,
                    tones: layout.trackTones(viewedPage: viewedPage),
                    label: layout.pageLabel(forPage: viewedPage),
                    canGoBack: viewedPage > 0,
                    canGoForward: viewedPage < layout.pageCount - 1,
                    onStep: step
                )
            }

            weekdayRow

            // A pack swapped for one of another length renders once before `play` resets `displayed`.
            grid(layout: layout, states: displayed.flatMap { $0.count == layout.totalDays ? $0 : nil } ?? layout.states)
                .onGeometryChange(for: CGFloat.self) {
                    $0.frame(in: .named(Self.coordinateSpace)).minY
                } action: { gridTop in
                    rideTop = gridTop
                }

            if hasFooter {
                // Holds the footer's place; the visible footer is the overlay that rides.
                footer
                    .padding(.top, 8)
                    .hidden()
                    .onGeometryChange(for: CGFloat.self) {
                        $0.frame(in: .named(Self.coordinateSpace)).minY + 8
                    } action: { footerTop in
                        footerRideLimit = max(0, footerTop - rideTop)
                    }
            }
        }
        .padding(.top, 16)
        .padding(.horizontal, 16)
        .padding(.bottom, 18)
        .coordinateSpace(.named(Self.coordinateSpace))
        .background { background(layout: layout) }
        .overlay {
            if hasFooter {
                ZStack(alignment: .bottom) {
                    Color.clear
                    PackCardFooterRide(
                        fill: surface.fill,
                        ceiling: footerCeiling,
                        rideLimit: footerRideLimit
                    ) {
                        footer
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 18)
                }
                .clipShape(RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous))
            }
        }
        .task(id: PlayKey(layout: layout, arrival: logArrival)) {
            await play(to: layout.states)
        }
        .onChange(of: layout.todayPage) {
            chosenPage = nil
        }
        .onChange(of: todaySlot(layout: layout) == nil, initial: true) { _, hidden in
            if hidden { todaySpot?.frame = nil }
        }
    }

    private struct PlayKey: Equatable {
        let layout: PackCardLayout
        let arrival: PackCardLogArrival
    }

    // MARK: Surface

    /// The card's colour, and during a check-in's wash the new colour spreading from today's pill.
    private func background(layout: PackCardLayout) -> some View {
        let shape = RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous)
        let wash = surface.wash
        return shape
            .fill(wash?.from ?? surface.fill)
            .shadow(
                color: wash.map { $0.spread >= 1 ? surface.shadow : $0.shadow } ?? surface.shadow,
                radius: surface.shadowRadius,
                y: surface.shadowY
            )
            .overlay {
                if let wash {
                    GeometryReader { proxy in
                        PackCardWashShape(
                            center: washCenter(layout: layout, in: proxy.size),
                            spread: wash.spread,
                            startRadius: 23 * tileScale
                        )
                        .fill(surface.fill)
                    }
                    .clipShape(shape)
                }
            }
    }

    /// Today's place among the tiles on the page in view.
    private func todaySlot(layout: PackCardLayout) -> Int? {
        guard let todayIndex else { return nil }
        let page = layout.dayIndices(onPage: viewedPage)
        return page.contains(todayIndex) ? todayIndex - page.lowerBound : nil
    }

    /// Today's pill in the card's own space, or the card's middle when the pill is on another page.
    private func washCenter(layout: PackCardLayout, in size: CGSize) -> CGPoint {
        guard let slot = todaySlot(layout: layout) else {
            return CGPoint(x: size.width / 2, y: size.height / 2)
        }
        let column = CGFloat(slot % PackCardLayout.daysPerWeek)
        let row = CGFloat(slot / PackCardLayout.daysPerWeek)
        let x = 16 + column * (tileSide + Self.columnGap) + tileSide / 2
        return CGPoint(
            x: layoutDirection == .rightToLeft ? size.width - x : x,
            y: rideTop + row * (tileSide + rowGap) + tileSide / 2
        )
    }

    // MARK: Weekdays

    private var weekdayRow: some View {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let symbols = calendar.shortStandaloneWeekdaySymbols
        let todayColumn = palette != nil ? todayIndex.flatMap { $0 < regimen.totalDays ? $0 % PackCardLayout.daysPerWeek : nil } : nil
        return HStack(spacing: Self.columnGap) {
            ForEach(0..<PackCardLayout.daysPerWeek, id: \.self) { column in
                let isToday = column == todayColumn
                Text(symbols[((dayOneWeekday ?? 1) - 1 + column) % PackCardLayout.daysPerWeek].uppercased(with: locale))
                    .contentTransition(.opacity)
                    .font(.pillie(11, weight: isToday ? .bold : .semibold))
                    .pillieTracking(11 * 0.06)
                    .foregroundStyle(weekdayColor(isToday: isToday))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, minHeight: 14)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.bottom, 2)
        .opacity(dayOneWeekday == nil ? 0 : 1)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: dayOneWeekday)
        .accessibilityHidden(true)
    }

    private func weekdayColor(isToday: Bool) -> Color {
        guard let palette else { return PackCardColor.weekday }
        return isToday ? palette.weekdayToday : palette.weekday
    }

    // MARK: Grid

    private func grid(layout: PackCardLayout, states: [PackTileState]) -> some View {
        // The outgoing and incoming pages overlap while paging, so they share a ZStack.
        ZStack(alignment: .top) {
            VStack(spacing: rowGap) {
                ForEach(layout.rows(onPage: viewedPage), id: \.lowerBound) { row in
                    HStack(spacing: Self.columnGap) {
                        ForEach(0..<PackCardLayout.daysPerWeek, id: \.self) { column in
                            let index = row.lowerBound + column
                            if row.contains(index) {
                                tile(at: index, state: states[index])
                            } else {
                                Color.clear.frame(width: tileSide, height: tileSide)
                            }
                        }
                    }
                }
            }
            .id(viewedPage)
            .transition(.push(from: pageForward == (layoutDirection == .leftToRight) ? .trailing : .leading))
        }
        // A short last page keeps the full page height so paging never shifts the screen below the card.
        .frame(
            maxWidth: .infinity,
            minHeight: layout.showsPager ? pageHeight : nil,
            alignment: .top
        )
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { gridWidth = $0 }
        // Clip at the card edge, not the grid edge, so rings, badges, and glows keep their overflow.
        .padding(16)
        .clipped()
        .padding(-16)
        .overlay {
            flag(layout: layout)
                .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0.2), value: flagIndex)
        }
        .contentShape(Rectangle())
        .simultaneousGesture(pageSwipe, including: layout.showsPager ? .all : .subviews)
    }

    @ViewBuilder
    private func tile(at index: Int, state: PackTileState) -> some View {
        let day = regimen.day(atIndex: index)
        let face = PackTile(kind: day.kind, state: state, isCrunching: crunching.contains(index))
            .scaleEffect(tileScale)
            .frame(width: tileSide, height: tileSide)
            .modifier(ReportsSpot(spot: index == todayIndex ? todaySpot : nil))
        if let onSelectDay {
            tileButton(face, day: day, state: state) { onSelectDay(index) }
                .accessibilityAddTraits(index == flagIndex ? .isSelected : [])
        } else {
            face
                .tileAccessibility(label: accessibilityLabel(for: day), value: accessibilityValue(for: day.kind, state: state))
                .accessibilityIdentifier("packTile.\(day.pillNumber ?? day.number)")
        }
    }

    private static var minimumHitSide: CGFloat { 44 }

    private func tileButton(
        _ face: some View, day: PackDay, state: PackTileState, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { face }
            .buttonStyle(PackTilePressStyle(reduceMotion: reduceMotion))
            .contentShape(Rectangle().inset(by: -max(0, (Self.minimumHitSide - tileSide) / 2)))
            .tileAccessibility(label: accessibilityLabel(for: day), value: accessibilityValue(for: day.kind, state: state))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
            .accessibilityIdentifier("packTile.\(day.pillNumber ?? day.number)")
    }

    @ViewBuilder
    private func flag(layout: PackCardLayout) -> some View {
        if let flagIndex, layout.dayIndices(onPage: viewedPage).contains(flagIndex) {
            let slot = flagIndex - layout.dayIndices(onPage: viewedPage).lowerBound
            let column = CGFloat(slot % PackCardLayout.daysPerWeek)
            let row = CGFloat(slot / PackCardLayout.daysPerWeek)
            let day = regimen.day(atIndex: flagIndex)
            PackFlag(number: day.pillNumber ?? day.number)
                .position(
                    x: column * (tileSide + Self.columnGap) + tileSide / 2,
                    y: row * (tileSide + rowGap) - Self.flagLift - PackFlag.height / 2
                )
                .transition(.offset(y: reduceMotion ? 0 : -8).combined(with: .opacity))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private static var flagLift: CGFloat { 7 }

    // MARK: Paging

    private var pageSwipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                let dx = value.translation.width
                guard abs(dx) > 40, abs(dx) > abs(value.translation.height) else { return }
                let towardsEnd = (dx < 0) == (layoutDirection == .leftToRight)
                step(towardsEnd ? 1 : -1)
            }
    }

    private func step(_ delta: Int) {
        let page = min(max(viewedPage + delta, 0), layout.pageCount - 1)
        guard page != viewedPage else { return }
        pageForward = delta > 0
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0)) {
            chosenPage = page
        }
    }

    // MARK: Pop cascade

    private func play(to target: [PackTileState]) async {
        crunching = []
        guard logArrival == .pops, let current = displayed, current.count == target.count else {
            displayed = logArrival == .lands ? PackPopSequence.landed(target, today: todayIndex) : target
            return
        }
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.25)) { displayed = target }
            return
        }
        var elapsed = Duration.zero
        for step in PackPopSequence.steps(from: current, to: target, regimen: regimen, visible: layout.dayIndices(onPage: viewedPage)) {
            if step.at > elapsed {
                try? await Task.sleep(for: step.at - elapsed)
                elapsed = step.at
            }
            guard !Task.isCancelled else { return }
            apply(step)
        }
    }

    private func apply(_ step: PackPopSequence.Step) {
        switch step.change {
        case .crunch:
            crunching.insert(step.index)
        case .settle(let state):
            withAnimation(state == .logged ? PillieMotion.animation(for: .rewardSpring) : .easeOut(duration: 0.2)) {
                displayed?[step.index] = state
                crunching.remove(step.index)
            }
        }
    }

    // MARK: Accessibility

    private func accessibilityLabel(for day: PackDay) -> String {
        switch day.kind {
        case .active:
            return PillieLocalization.formatted("pack_card.tile.pill", locale: locale, arguments: day.number)
        case .sugarPill:
            return PillieLocalization.formatted("pack_card.tile.sugar_pill", locale: locale, arguments: day.number)
        case .noPill:
            return PillieLocalization.formatted(
                "pack_card.tile.break_day", locale: locale, arguments: day.number - regimen.activeDays
            )
        }
    }

    private func accessibilityValue(for kind: PackDay.Kind, state: PackTileState) -> String {
        if kind == .noPill {
            return state == .today ? PillieLocalization.string("pack_card.tile.state.today", locale: locale) : ""
        }
        let key = switch state {
        case .sealed: "pack_card.tile.state.sealed"
        case .popped: "pack_card.tile.state.taken"
        case .today: "pack_card.tile.state.today"
        case .logged: "pack_card.tile.state.taken_today"
        case .late: "pack_card.tile.state.late"
        case .missed: "pack_card.tile.state.missed"
        }
        return PillieLocalization.string(key, locale: locale)
    }
}

/// Writes its global frame into the spot on layout. Nil reports nothing.
private struct ReportsSpot: ViewModifier {
    let spot: ScreenSpot?

    func body(content: Content) -> some View {
        if let spot {
            content.onGeometryChange(for: CGRect.self) {
                $0.frame(in: .global)
            } action: { frame in
                spot.frame = frame
            }
        } else {
            content
        }
    }
}

private extension View {
    func tileAccessibility(label: String, value: String) -> some View {
        contentShape(.accessibility, Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(value)
    }
}

private struct PackTilePressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .animation(.spring(duration: 0.3, bounce: 0.4), value: configuration.isPressed)
    }
}

private struct PackFlag: View {
    static let height: CGFloat = 29

    let number: Int

    var body: some View {
        VStack(spacing: 0) {
            PackNumberChip(number: number, size: .flag)
            FlagPointer()
                .fill(PillieTheme.textPrimary)
                .frame(width: 10, height: 5)
        }
        .fixedSize()
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

private struct FlagPointer: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Pager

private struct PackCardPager: View {
    let palette: PackCardPalette?
    let tones: [PackTrackTone]
    let label: PackPageLabel
    let canGoBack: Bool
    let canGoForward: Bool
    let onStep: (Int) -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        if let palette {
            a2(palette)
        } else {
            classic
        }
    }

    /// ENG-253: a 5 tall week track, then a 25 tall row with the icon set's chevrons
    /// at 20 and the label at 14, 36 in all.
    private func a2(_ palette: PackCardPalette) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 3) {
                ForEach(Array(tones.enumerated()), id: \.offset) { _, tone in
                    Capsule()
                        .fill(PackCardColor.track(tone, palette: palette))
                        .frame(height: 5)
                }
            }
            .accessibilityHidden(true)

            HStack(spacing: 8) {
                a2Arrow(back: true)
                Text(labelText)
                    .font(.pillie(14, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText())
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                a2Arrow(back: false)
            }
            .frame(minHeight: 25)
        }
        .padding(.horizontal, 2)
    }

    private func a2Arrow(back: Bool) -> some View {
        let enabled = back ? canGoBack : canGoForward
        return Button {
            onStep(back ? -1 : 1)
        } label: {
            PillieIcon(back ? .chevronLeft : .chevronRight, tone: .ink, size: 20)
                .dynamicTypeSize(.large)
                .frame(width: 20, height: 25)
                .contentShape(Rectangle().inset(by: -12))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.3)
        .accessibilityLabel(PillieLocalization.string(
            back ? "pack_card.pager.previous" : "pack_card.pager.next", locale: locale
        ))
    }

    private var classic: some View {
        VStack(spacing: 8) {
            HStack(spacing: 3) {
                ForEach(Array(tones.enumerated()), id: \.offset) { _, tone in
                    Capsule()
                        .fill(PackCardColor.track(tone))
                        .frame(height: 6)
                }
            }
            .accessibilityHidden(true)

            HStack(spacing: 8) {
                arrow(back: true)
                Text(labelText)
                    .font(.pillie(13, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText())
                arrow(back: false)
            }
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 4)
    }

    private var labelText: String {
        switch label {
        case let .weeks(first, last, total):
            return PillieLocalization.formatted(
                "pack_card.pager.weeks_range", locale: locale, arguments: first, last, total
            )
        case let .week(week, total):
            return PillieLocalization.formatted("pack_card.pager.week_single", locale: locale, arguments: week, total)
        }
    }

    private func arrow(back: Bool) -> some View {
        let enabled = back ? canGoBack : canGoForward
        return Button {
            onStep(back ? -1 : 1)
        } label: {
            PagerChevron()
                .stroke(PillieTheme.textPrimary, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                .frame(width: 12, height: 12)
                .scaleEffect(x: back ? 1 : -1)
                .flipsForRightToLeftLayoutDirection(true)
                .frame(width: 28, height: 28)
                .background(Circle().fill(PackCardColor.pagerButton))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(PillieLocalization.string(
            back ? "pack_card.pager.previous" : "pack_card.pager.next", locale: locale
        ))
    }
}

/// A left-pointing chevron in a 12pt box.
private struct PagerChevron: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.width * 0.68, y: rect.height * 0.15))
        path.addLine(to: CGPoint(x: rect.width * 0.32, y: rect.height * 0.5))
        path.addLine(to: CGPoint(x: rect.width * 0.68, y: rect.height * 0.85))
        return path
    }
}

private enum PackCardColor {
    static let weekday = Color(hex: "A8A29E")
    static let pagerButton = Color(hex: "F5F5F4")

    static func track(_ tone: PackTrackTone, palette: PackCardPalette) -> Color {
        switch tone {
        case .passed: palette.trackPassed
        case .viewed: palette.trackViewed
        case .upcoming: palette.trackAhead
        case .upcomingBreak: palette.trackAheadBreak
        }
    }

    static func track(_ tone: PackTrackTone) -> Color {
        switch tone {
        case .passed: return PillieTheme.hairlineStrong
        case .viewed: return PillieTheme.coral
        case .upcoming: return Color(hex: "FFE1DE")
        case .upcomingBreak: return Color(hex: "E3EBE2")
        }
    }
}

extension PackCard where Footer == EmptyView {
    init(
        regimen: PackRegimen,
        dayOneWeekday: Int?,
        todayIndex: Int?,
        marks: [Int: PackTileMark] = [:],
        onSelectDay: ((Int) -> Void)? = nil,
        logArrival: PackCardLogArrival = .pops,
        @ViewBuilder header: () -> Header
    ) {
        self.init(
            regimen: regimen,
            dayOneWeekday: dayOneWeekday,
            todayIndex: todayIndex,
            marks: marks,
            onSelectDay: onSelectDay,
            logArrival: logArrival,
            header: header,
            footer: { EmptyView() }
        )
    }
}

// MARK: - Riding footer

/// The footer as drawn, lifted to stay under `ceiling` (global y) while the card's
/// end is below it. Scroll geometry drives the lift through `visualEffect`, so a
/// scroll re-renders nothing. The pack slides under it through a 16 pt fade into
/// the card colour, which fills down to the card's end; the card's clip cuts the rest.
private struct PackCardFooterRide<Content: View>: View {
    let fill: Color
    let ceiling: CGFloat?
    let rideLimit: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        content
            .background(alignment: .top) {
                // A footer that cannot ride has no pack to hide, and draws nothing over a wash.
                if ceiling != nil {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [fill.opacity(0), fill], startPoint: .top, endPoint: .bottom)
                            .frame(height: Self.fade)
                        fill.frame(height: 600)
                    }
                    .padding(.horizontal, -16)
                    .offset(y: -Self.fade)
                    .allowsHitTesting(false)
                }
            }
            .visualEffect { [ceiling, rideLimit] content, proxy in
                content.offset(y: -Self.lift(maxY: proxy.frame(in: .global).maxY, ceiling: ceiling, limit: rideLimit))
            }
    }

    private static var fade: CGFloat { 16 }

    nonisolated static func lift(maxY: CGFloat, ceiling: CGFloat?, limit: CGFloat) -> CGFloat {
        guard let ceiling else { return 0 }
        return min(max(0, maxY - ceiling), limit)
    }
}

// MARK: - Previews

private struct PackCardPreviewHeader: View {
    let title: String

    var body: some View {
        Text(verbatim: title)
            .font(.pillie(16, weight: .bold))
            .foregroundStyle(PillieTheme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private func packCardPreview(_ title: String, _ regimen: PackRegimen, today: Int?) -> some View {
    PackCard(regimen: regimen, dayOneWeekday: 2, todayIndex: today) {
        PackCardPreviewHeader(title: title)
    }
    .padding(16)
    .background(PillieTheme.bg)
}

#Preview("21+7") {
    packCardPreview("21+7", PackRegimen(activeDays: 21, breakDays: 7), today: 11)
}

#Preview("21 only") {
    packCardPreview("21 only", PackRegimen(activeDays: 21, breakDays: 7, breakKind: .noPills), today: 22)
}

#Preview("24+4") {
    packCardPreview("24+4", PackRegimen(activeDays: 24, breakDays: 4), today: 23)
}

#Preview("26+2") {
    packCardPreview("26+2", PackRegimen(activeDays: 26, breakDays: 2), today: 26)
}

#Preview("Every day") {
    packCardPreview("Every day", PackRegimen(activeDays: 28, breakDays: 0), today: 0)
}

#Preview("21+4") {
    packCardPreview("21+4", PackRegimen(activeDays: 21, breakDays: 4, breakKind: .noPills), today: 22)
}

#Preview("88+3") {
    packCardPreview("88+3", PackRegimen(activeDays: 88, breakDays: 3), today: 39)
}
