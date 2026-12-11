//
//  HistoryMonthSlideHost.swift
//  Pillie
//

import OSLog
import SwiftUI
import UIKit

/// Owns the displayed month and week, their cached models and the white month
/// card. The month strip and the week strip live in UIKit so a drag does not
/// rebuild the chips, the header or the day slot.
struct HistoryMonthSlideHost: View {
    @Environment(PillStore.self) private var store
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var banner: AnyView?
    /// Rewrites a past day. Returns false when the store refused the correction.
    var onCorrect: (DayCorrectionOutcome, HistoryEditableDay) -> Bool

    @State private var displayedMonth: Date = MonthCursor.monthStart(for: Date())
    @State private var committed = CommittedMonth.empty
    @State private var breakIn: Int?
    @State private var changeIn: HistoryChangeCountdown?
    @State private var streak = 0
    @State private var generation = 0
    @State private var lastKey: ReloadKey?
    @State private var pageCache = HistoryMonthPageCache()
    @State private var pagerControl = HistoryMonthPagerControl()
    /// The first day of the week the folded strip shows, and the week the month folds to.
    @State private var weekStart = Date.distantPast
    @State private var stay = HistoryStayWeek()
    @State private var weekPagerControl = HistoryMonthPagerControl()
    /// The month a chevron or the Today button is taking the folded strip to; read by that slide's commit.
    @State private var weekJumpMonth: Date?
    @State private var selection = HistoryDaySelection()
    /// The selected day's card. Nil shows the month's own slot, today's card in the current month.
    @State private var selectedDay: HistoryDaySlotContent.Day?
    @State private var fold = HistoryFold()
    @State private var turn = HistoryMonthTurn()
    /// The shown week's past days, under the folded week. Read from the store when the week changes, never in `body`.
    @State private var dayList: [HistoryDayListRow] = []
    @State private var dayListHeight: CGFloat = 0
    /// Set by `pillie://debug/history-fold?rm=1`: the simulator has no Reduce Motion switch a flow can reach.
    @State private var forcesReduceMotion = false

    private let performanceTier = PerformanceTier.current

    private var source: HistoryMonthSource {
        HistoryMonthSource(store: store, locale: locale)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)

            HistoryStatChips(done: committed.doneCount, missed: committed.missedCount, breakIn: breakIn, changeIn: changeIn)
                .equatable()
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion), value: committed.doneCount)
                .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion), value: committed.missedCount)

            if let banner {
                banner
                    .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            }

            monthCard
                .padding(.horizontal, 6)
                // The page never gets shorter when a short list takes the place of the folded weeks.
                .padding(.bottom, fold.isFolded ? max(0, foldTravel - dayListHeight) : 0)
        }
        // A pane can be built before it is on screen, so the models follow a key read
        // at render rather than change callbacks that may run while it is hidden.
        .task(id: reloadKey) {
            apply(reloadKey)
        }
        .onAppear {
            fold.prepare()
            showCurrentMonthIfNeeded()
        }
        .onChange(of: fold.isFolded) {
            tick("fold")
        }
        #if DEBUG || PILLIE_FRAME_PROBE
        .onReceive(NotificationCenter.default.publisher(for: .pillieMeasureNavigateMonth)) { note in
            guard let delta = note.userInfo?["delta"] as? Int else { return }
            restingPager?.navigate(by: delta)
        }
        .onReceive(NotificationCenter.default.publisher(for: .pillieHistoryFold)) { note in
            runFoldCommand(note.userInfo)
        }
        #endif
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(PillieLocalization.string("history.navigation.title", locale: locale))
                .font(.pillie(42, weight: .extraBold))
                .pillieTracking(-0.84)
                .foregroundStyle(PillieTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)

            if streak > 0 {
                HistoryStreakChip(streak: streak)
            }
        }
    }

    private var monthCard: some View {
        VStack(spacing: HistoryMonthMetrics.rowSpacing) {
            monthHeader
                .padding(.bottom, 10)
            weekdayRow
            monthPages
            belowTheWeeks
                .modifier(HistoryFoldLowerLift(fold: fold, travel: foldTravel))
        }
        .padding(.top, 22)
        .padding(.bottom, 14)
        .padding(.horizontal, 14)
        .modifier(HistoryFoldCardBackground(fold: fold, travel: foldTravel, listHeight: dayListHeight))
        .background {
            HistoryFoldPanSurface(fold: fold, travel: foldTravel, reduceMotion: foldsWithoutMotion)
                .accessibilityHidden(true)
        }
    }

    private var foldsWithoutMotion: Bool {
        reduceMotion || forcesReduceMotion
    }

    /// The day card's travel for the displayed month.
    private var foldTravel: CGFloat {
        HistoryFoldGeometry(weekCount: committed.weekCount, stayIndex: 0).travel
    }

    /// The grabber, the day card and the day list ride together, one point per point of finger.
    private var belowTheWeeks: some View {
        VStack(spacing: 0) {
            VStack(spacing: HistoryMonthMetrics.rowSpacing) {
                HistoryMonthGrabber(isFolded: fold.isFolded) {
                    fold.toggle(reduceMotion: foldsWithoutMotion)
                }
                HistoryDaySlot(content: selectedDay.map { .selected($0) } ?? committed.slot, onCorrect: correct)
                    .equatable()
            }
            // On a first day there is nothing to list, so the day card ends the white card (ENG-256).
            if !dayList.isEmpty {
                // The list takes room only once the month is folded; until then it is drawn over the open card's edge.
                Color.clear
                    .frame(height: fold.isFolded ? dayListHeight : 0)
                    .overlay(alignment: .top) {
                        HistoryDayList(rows: dayList, selection: selection, onSelect: selectListDay)
                            .equatable()
                            .padding(.top, HistoryMonthMetrics.rowSpacing)
                            .fixedSize(horizontal: false, vertical: true)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dayListHeight = $0 }
                            .modifier(HistoryFoldListReveal(fold: fold, height: dayListHeight))
                    }
            }
        }
    }

    private var monthHeader: some View {
        HStack(spacing: 0) {
            Text(committed.title)
                .font(.pillie(20, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .contentTransition(.opacity)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("historyMonthTitle")

            HStack(spacing: 18) {
                if !isAtToday {
                    HistoryTodayButton(action: showToday)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
                chevron(.chevronLeft, delta: -1, faint: committed.isBeforeStart, key: "history.month.previous")
                    .accessibilityIdentifier("historyMonthPrevious")
                chevron(.chevronRight, delta: 1, faint: committed.isCurrent, key: "history.month.next")
                    .accessibilityIdentifier("historyMonthNext")
            }
            .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: foldsWithoutMotion), value: isAtToday)
        }
    }

    /// Open, History is at today on today's month; folded, on today's week.
    private var isAtToday: Bool {
        fold.isFolded ? weekStart == todayWeek : committed.isCurrent
    }

    private var todayWeek: Date {
        HistoryWeekCursor.weekStart(holding: store.today, calendar: source.calendar)
    }

    private func chevron(_ glyph: PillieIcon.Glyph, delta: Int, faint: Bool, key: String) -> some View {
        Button {
            stepMonth(by: delta)
        } label: {
            PillieIcon(glyph, tone: faint ? .muted : .ink, size: 20)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(-6)
        .accessibilityLabel(PillieLocalization.string(key, locale: locale))
    }

    private var weekdayRow: some View {
        HStack(spacing: 0) {
            // Localized initials can repeat; the fixed weekday position is the stable identity.
            ForEach(Array(committed.weekdays.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.pillie(12, weight: .bold))
                    .foregroundStyle(PillieTheme.textFaint)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    private var monthPager: some View {
        HistoryFoldStrip(fold: fold, kind: .month, pager: HistoryMonthPager(
            displayedMonth: displayedMonth,
            generation: generation,
            makePage: pageView(for:),
            control: pagerControl,
            turn: turn,
            onCommit: commitMonth,
            onSettle: settleMonth,
            constrainedMotion: performanceTier == .constrained,
            reduceMotion: foldsWithoutMotion
        ))
        // Every page is laid out at the tallest month, so a page never relayouts;
        // the fold's clip shows only the displayed month's weeks.
        .frame(
            height: HistoryMonthMetrics.tallestWeeksHeight
                + HistoryMonthMetrics.clipOutsetTop + HistoryMonthMetrics.selectionOutset,
            alignment: .top
        )
        .overlay(alignment: .top) { foldArrivals }
        .overlay(alignment: .top) { weekPager }
        .modifier(HistoryFoldWeeksClip(fold: fold, weekCount: committed.weekCount))
        .contentShape(Rectangle())
        .overlay {
            // One finger pages whichever strip is at rest; mid-fold it pages neither.
            HorizontalMonthDragSurface(
                onChanged: { restingPager?.updateDrag($0) },
                onEnded: { restingPager?.endDrag(translation: $0, velocity: $1) },
                onCancelled: { restingPager?.cancelDrag() }
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .offset(y: -HistoryMonthMetrics.clipOutsetTop)
    }

    /// The folded strip: the same three-page pager, a week to a page. It sits where
    /// the month's staying row lands, so the swap at a landing moves nothing.
    private var weekPager: some View {
        HistoryFoldStrip(fold: fold, kind: .week, pager: HistoryMonthPager(
            unit: .week,
            displayedMonth: weekStart,
            generation: generation,
            makePage: weekPageView(for:),
            control: weekPagerControl,
            onCommit: commitWeek,
            onSettle: settleWeek,
            constrainedMotion: performanceTier == .constrained,
            reduceMotion: foldsWithoutMotion
        ))
        .frame(
            height: HistoryMonthMetrics.rowHeight
                + HistoryMonthMetrics.clipOutsetTop + HistoryMonthMetrics.selectionOutset
        )
    }

    private var restingPager: HistoryMonthPagerControl? {
        if fold.showsWeek { return weekPagerControl }
        return fold.progress == 0 ? pagerControl : nil
    }

    /// The room the weeks take in the card: the month open, one row folded. The
    /// pager sits over it and is clipped by the fold, so a fold lays nothing out.
    private var monthPages: some View {
        Color.clear
            .frame(height: fold.isFolded
                ? HistoryMonthMetrics.rowHeight
                : HistoryMonthMetrics.weeksHeight(weekCount: committed.weekCount))
            .overlay(alignment: .top) { monthPager }
    }

    private func pageView(for month: Date) -> AnyView {
        let entry = pageCache.entry(for: month, source: source)
        let changeAnimation = pageCache.takeChangeAnimation(for: month) ? standardAnimation : nil
        let tap = { (day: Int) in selectDay(day, in: month) }
        return AnyView(
            HistoryMonthPage(
                model: entry.model,
                selection: selection,
                stay: stay,
                fold: fold,
                changeAnimation: changeAnimation,
                onDayTap: tap,
                turn: turn
            )
            .equatable()
            .environment(\.locale, locale)
        )
    }

    private func weekParts(for week: Date) -> [HistoryWeekPage.Part] {
        let source = source
        let calendar = source.calendar
        return HistoryWeekCursor.months(touching: week, calendar: calendar).compactMap { month -> HistoryWeekPage.Part? in
            let model = pageCache.entry(for: month, source: source).model
            let row = HistoryWeekCursor.row(ofWeek: week, inMonth: month, calendar: calendar)
            guard model.weeks.indices.contains(row) else { return nil }
            return HistoryWeekPage.Part(month: month, monthID: model.id, row: model.weeks[row])
        }
    }

    /// The other month's days of the shown week, riding in over the month as it folds.
    /// The week pager clips to one row, so they cannot travel inside it.
    private var foldArrivals: some View {
        HistoryWeekPage(
            parts: weekParts(for: weekStart),
            selection: selection,
            stay: stay,
            fold: fold,
            arrivalsOnly: true
        )
        .equatable()
        .environment(\.locale, locale)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func weekPageView(for week: Date) -> AnyView {
        let parts = weekParts(for: week)
        let changeAnimation = pageCache.takeChangeAnimation(forWeek: week) ? standardAnimation : nil
        return AnyView(
            HistoryWeekPage(
                parts: parts,
                selection: selection,
                stay: stay,
                fold: fold,
                changeAnimation: changeAnimation,
                onDayTap: { month, day in selectDay(day, in: month) }
            )
            .equatable()
            .environment(\.locale, locale)
        )
    }

    private var standardAnimation: Animation? {
        PillieMotion.animation(for: .standard, accessibilityReduceMotion: reduceMotion, performanceTier: performanceTier)
    }

    private func selectDay(_ day: Int, in month: Date) {
        let monthStart = MonthCursor.monthStart(for: month)
        guard let date = Calendar.current.date(byAdding: .day, value: day - 1, to: monthStart) else { return }
        select(date)
    }

    /// The day card sits above the list, so the page goes back to its top to show the day that was picked.
    private func selectListDay(_ row: HistoryDayListRow) {
        select(row.date)
        fold.scrollToTop?()
    }

    /// Tapping a day shows it in the day card; tapping it again, or today, goes back to today.
    private func select(_ date: Date) {
        let goesBack = Calendar.current.isDate(date, inSameDayAs: store.today) || selection.date == date
        let content = goesBack ? nil : source.dayContent(for: date)
        guard goesBack || content != nil else { return }
        let monthStart = MonthCursor.monthStart(for: date)
        withAnimation(standardAnimation) {
            if content != nil {
                // A day in a week that crosses a month edge can sit in the other month; the title follows it.
                if monthStart != displayedMonth {
                    displayedMonth = monthStart
                    pageCache.cancelChangeAnimation()
                    committed = committedMonth(for: monthStart)
                }
                selection.select(
                    date,
                    monthID: MonthCursor.identity(for: monthStart),
                    day: Calendar.current.component(.day, from: date)
                )
                showWeek(HistoryWeekCursor.weekStart(holding: date, calendar: source.calendar), in: monthStart)
            } else {
                selection.clear()
                // Folded, the strip stays on the week she paged to; the Today button is the way back.
                if !fold.isFolded { showRestingWeek(of: displayedMonth) }
            }
            selectedDay = content
        }
        // A missed day's card carries "Where to check" (ENG-322). On an open month that pushes
        // its answers under the tab capsule, so the month folds to its week to give the card room.
        if content?.whereToCheck != nil, !fold.isFolded, !fold.isSettling {
            fold.toggle(reduceMotion: foldsWithoutMotion)
        }
    }

    // MARK: - The shown week

    /// Points the strip, the month's staying row and the day list at one week of `month`.
    private func showWeek(_ week: Date, in month: Date) {
        let source = source
        weekStart = week
        stay.set(
            monthID: MonthCursor.identity(for: month),
            row: HistoryWeekCursor.row(ofWeek: week, inMonth: month, calendar: source.calendar)
        )
        dayList = source.dayList(weekStarting: week)
        if dayList.isEmpty { dayListHeight = 0 }
    }

    /// A month rests on this week, or on the week nearest today.
    private func restingWeek(of month: Date) -> Date {
        let source = source
        return HistoryWeekCursor.weekStart(
            ofRow: pageCache.entry(for: month, source: source).model.restingWeek,
            inMonth: month,
            calendar: source.calendar
        )
    }

    private func showRestingWeek(of month: Date) {
        showWeek(restingWeek(of: month), in: month)
    }

    /// False on first load, after a reset, and after a language change moved the first weekday.
    private var weekBelongsToDisplayedMonth: Bool {
        let calendar = source.calendar
        return HistoryWeekCursor.weekStart(holding: weekStart, calendar: calendar) == weekStart
            && HistoryWeekCursor.months(touching: weekStart, calendar: calendar).contains(displayedMonth)
    }

    // MARK: - Paging

    /// The chevrons step a month. Folded, the strip slides to that month's resting week.
    private func stepMonth(by delta: Int) {
        guard fold.isFolded else {
            pagerControl.navigate(by: delta)
            return
        }
        let month = MonthCursor.month(byAdding: delta, to: committed.month)
        showFoldedWeek(restingWeek(of: month), in: month)
    }

    private func showToday() {
        let month = MonthCursor.monthStart(for: store.today)
        if fold.isFolded {
            showFoldedWeek(todayWeek, in: month)
        } else {
            pagerControl.jump(to: month)
        }
    }

    private func showFoldedWeek(_ week: Date, in month: Date) {
        guard fold.showsWeek else { return }
        guard week != weekStart else {
            // The same week under the other month's name: only the title and the chips change.
            guard month != committed.month else { return }
            displayedMonth = month
            withAnimation(standardAnimation) {
                committed = committedMonth(for: month)
                clearSelection()
            }
            showWeek(week, in: month)
            tick("page")
            return
        }
        weekJumpMonth = month
        if !weekPagerControl.jump(to: week) { weekJumpMonth = nil }
    }

    private func clearSelection() {
        selection.clear()
        selectedDay = nil
    }

    /// A correction is the standard change (MOTION.md): the month cell, the chips and
    /// the day card move together in 250 ms, with no wash and no bounce.
    private func correct(_ outcome: DayCorrectionOutcome, _ day: HistoryEditableDay) {
        withAnimation(standardAnimation) {
            guard onCorrect(outcome, day) else { return }
            pageCache.animateNextChange(of: displayedMonth, week: weekStart)
            apply(reloadKey)
        }
    }

    private func commitMonth(_ nextMonth: Date) {
        displayedMonth = nextMonth
        pageCache.cancelChangeAnimation()
        // Until the slide settles the new month folds to its own resting week.
        stay.clear()
        let next = committedMonth(for: nextMonth)
        withAnimation(standardAnimation) {
            committed = next
            clearSelection()
        }
        tick("page")
        recordProbeHeight()
    }

    /// After a month slide: the strip and the list move to the new month's week
    /// here, so the frame that starts the slide binds nothing.
    private func settleMonth() {
        showRestingWeek(of: displayedMonth)
        warmAroundDisplayedMonth()
    }

    /// A week slide was decided. The title, the chips and the list follow now;
    /// the month under the strip follows once the slide settles (`settleWeek`).
    private func commitWeek(_ nextWeek: Date) {
        let source = source
        let month = weekJumpMonth ?? HistoryWeekCursor.month(
            showing: nextWeek,
            keeping: committed.month,
            today: store.today,
            calendar: source.calendar
        )
        weekJumpMonth = nil
        weekStart = nextWeek
        pageCache.cancelChangeAnimation()
        let rows = source.dayList(weekStarting: nextWeek)
        let next = month == committed.month ? nil : committedMonth(for: month)
        withAnimation(standardAnimation) {
            if let next { committed = next }
            clearSelection()
            dayList = rows
            if rows.isEmpty { dayListHeight = 0 }
        }
        tick("page")
    }

    private func settleWeek() {
        let month = committed.month
        if displayedMonth != month { displayedMonth = month }
        stay.set(
            monthID: MonthCursor.identity(for: month),
            row: HistoryWeekCursor.row(ofWeek: weekStart, inMonth: month, calendar: source.calendar)
        )
        recordProbeHeight()
        warmAroundDisplayedMonth()
    }

    /// Light and sparing (feedback F9): a fold landing and a page that was
    /// decided. Nothing plays while a finger is still dragging.
    private func tick(_ cause: StaticString) {
        InteractionFeedback.live.perform(.lowRiskTap)
        #if DEBUG
        Self.hapticLog.debug("history haptic: \(cause, privacy: .public)")
        #endif
    }

    #if DEBUG
    private static let hapticLog = Logger(subsystem: "com.idrisskone.pillie", category: "haptics")
    #endif

    private func committedMonth(for month: Date) -> CommittedMonth {
        let entry = pageCache.entry(for: month, source: source)
        let currentMonth = MonthCursor.monthStart(for: store.today)
        return CommittedMonth(
            month: month,
            title: month.formatted(Date.FormatStyle().month(.wide).year().locale(locale)),
            weekdays: pageCache.weekdays(source: source),
            weekCount: max(entry.model.weeks.count, 1),
            doneCount: entry.model.doneCount,
            missedCount: entry.model.missedCount,
            slot: entry.slot,
            isCurrent: month == currentMonth,
            isBeforeStart: { if case .beforeStart = entry.slot { true } else { false } }()
        )
    }

    private var reloadKey: ReloadKey {
        ReloadKey(
            protocolChangeVersion: store.protocolChangeVersion,
            dayRecordsRevision: store.dayRecordsRevision,
            canCoveredDays: store.canCoveredDays,
            today: store.today,
            reminderHour: store.reminderHour,
            reminderMinute: store.reminderMinute,
            locale: locale.identifier
        )
    }

    private func apply(_ key: ReloadKey) {
        // A correction applies its key right away, so the task that follows has nothing to do.
        guard key != lastKey else { return }
        if lastKey?.protocolChangeVersion != key.protocolChangeVersion || lastKey?.today != key.today {
            displayedMonth = MonthCursor.monthStart(for: key.today)
            clearSelection()
            weekStart = .distantPast
        }
        lastKey = key
        reloadAll()
    }

    /// History opens on the current month, as it always has, and folded on this week.
    private func showCurrentMonthIfNeeded() {
        let current = MonthCursor.monthStart(for: store.today)
        guard lastKey != nil, displayedMonth != current || (fold.isFolded && weekStart != todayWeek) else { return }
        displayedMonth = current
        committed = committedMonth(for: current)
        clearSelection()
        showRestingWeek(of: current)
        recordProbeHeight()
        warmAroundDisplayedMonth()
    }

    private func reloadAll() {
        pageCache.reset()
        generation &+= 1
        committed = committedMonth(for: displayedMonth)
        breakIn = source.daysUntilNextBreak()
        changeIn = source.nextChange()
        streak = store.currentStreak
        if let date = selection.date {
            selectedDay = source.dayContent(for: date)
            if selectedDay == nil { selection.clear() }
        }
        // A week that no longer belongs to the month (first load, a new day, a new
        // method, a new week order) gives way to the month's resting week; any other week is kept.
        if weekBelongsToDisplayedMonth {
            showWeek(weekStart, in: displayedMonth)
        } else {
            showRestingWeek(of: displayedMonth)
        }
        recordProbeHeight()
        warmAroundDisplayedMonth()
    }

    #if DEBUG || PILLIE_FRAME_PROBE
    /// `pillie://debug/history-fold` pins a progress; the frame probe taps and drags.
    private func runFoldCommand(_ info: [AnyHashable: Any]?) {
        if let progress = info?["progress"] as? Double {
            fold.pin(progress: progress)
        }
        if let reduced = info?["reduceMotion"] as? Bool {
            forcesReduceMotion = reduced
        }
        switch info?["action"] as? String {
        case "toggle": fold.toggle(reduceMotion: foldsWithoutMotion)
        case "drag-fold": fold.runScriptedDrag(folding: true, travel: foldTravel)
        case "drag-unfold": fold.runScriptedDrag(folding: false, travel: foldTravel)
        case "page-next": restingPager?.navigate(by: 1)
        case "page-previous": restingPager?.navigate(by: -1)
        default: break
        }
    }
    #endif

    /// Builds the neighbours after a page settles, so the frame that starts a slide
    /// only moves layers.
    private func warmAroundDisplayedMonth() {
        let source = source
        for offset in [-1, 1, -2, 2] {
            _ = pageCache.entry(for: MonthCursor.month(byAdding: offset, to: displayedMonth), source: source)
        }
        pageCache.trim(around: displayedMonth)
    }

    private func recordProbeHeight() {
        #if DEBUG || PILLIE_FRAME_PROBE
        TabSwitchFrameProbe.shared.recordLayout(
            name: "calendar",
            key: MonthCursor.identity(for: displayedMonth),
            value: HistoryMonthMetrics.weeksHeight(weekCount: committed.weekCount)
        )
        #endif
    }
}

private struct ReloadKey: Equatable {
    let protocolChangeVersion: Int
    let dayRecordsRevision: Int
    /// A bought watering can changes the streak and a day's card without touching the records.
    let canCoveredDays: Set<DayStamp>
    let today: Date
    /// Today's card reads the reminder time, which a Settings edit changes without touching the records.
    let reminderHour: Int
    let reminderMinute: Int
    let locale: String
}

private struct CommittedMonth: Equatable {
    var month: Date
    var title: String
    var weekdays: [String]
    var weekCount: Int
    var doneCount: Int
    var missedCount: Int
    var slot: HistoryDaySlotContent
    var isCurrent: Bool
    var isBeforeStart: Bool

    static let empty = CommittedMonth(
        month: .distantPast,
        title: "",
        weekdays: [],
        weekCount: 5,
        doneCount: 0,
        missedCount: 0,
        slot: .today(.init(date: "", title: nil, detail: nil, mark: .pillTile("PackTileActive"), ring: .today, correction: nil, whereToCheck: nil)),
        isCurrent: true,
        isBeforeStart: false
    )
}

@MainActor
private final class HistoryMonthPageCache {
    struct Entry {
        let model: HistoryMonthModel
        let slot: HistoryDaySlotContent
    }

    private var entries: [String: Entry] = [:]
    private var cachedWeekdays: [String]?
    private var changeAnimationMonth: String?
    private var changeAnimationWeek: Date?

    func entry(for month: Date, source: HistoryMonthSource) -> Entry {
        let key = MonthCursor.identity(for: month)
        if let cached = entries[key] { return cached }
        let snapshots = source.store.monthSnapshots(for: month)
        let entry = Entry(
            model: source.model(for: month, snapshots: snapshots),
            slot: source.slotContent(for: month)
        )
        entries[key] = entry
        return entry
    }

    func weekdays(source: HistoryMonthSource) -> [String] {
        if let cachedWeekdays { return cachedWeekdays }
        let value = source.weekdaySymbols
        cachedWeekdays = value
        return value
    }

    func reset() {
        entries.removeAll(keepingCapacity: true)
        cachedWeekdays = nil
    }

    /// The next bind of this month, and of this week's strip page, animates its cells, once.
    func animateNextChange(of month: Date, week: Date) {
        changeAnimationMonth = MonthCursor.identity(for: month)
        changeAnimationWeek = week
    }

    func cancelChangeAnimation() {
        changeAnimationMonth = nil
        changeAnimationWeek = nil
    }

    func takeChangeAnimation(forWeek week: Date) -> Bool {
        guard changeAnimationWeek == week else { return false }
        changeAnimationWeek = nil
        return true
    }

    func takeChangeAnimation(for month: Date) -> Bool {
        guard changeAnimationMonth == MonthCursor.identity(for: month) else { return false }
        changeAnimationMonth = nil
        return true
    }

    func trim(around month: Date) {
        let keep = Set((-2...2).map { offset in
            MonthCursor.identity(for: MonthCursor.month(byAdding: offset, to: month))
        })
        entries = entries.filter { keep.contains($0.key) }
    }
}

/// A horizontal-only month pan that explicitly wins over the surrounding
/// vertical scroll view. The recognizer is installed on the ancestor
/// `UIScrollView` (so it sees touches that land on SwiftUI day buttons) but
/// only begins for horizontal drags that start inside this surface's bounds;
/// the scroll view waits for it to fail before scrolling vertically, so a
/// drag never moves both axes at once and a swipe on the adherence card does
/// not change months.
private struct HorizontalMonthDragSurface: UIViewRepresentable {
    var onChanged: (CGFloat) -> Void
    var onEnded: (_ translation: CGFloat, _ velocity: CGFloat) -> Void
    var onCancelled: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onChanged: onChanged,
            onEnded: onEnded,
            onCancelled: onCancelled
        )
    }

    func makeUIView(context: Context) -> MonthDragSurfaceView {
        let view = MonthDragSurfaceView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        view.isUserInteractionEnabled = false

        context.coordinator.surfaceView = view
        view.didMoveToWindowHandler = { [weak view, weak coordinator = context.coordinator] in
            guard let view, let coordinator else { return }
            coordinator.attach(toScrollViewFrom: view)
        }

        return view
    }

    func updateUIView(_ uiView: MonthDragSurfaceView, context: Context) {
        context.coordinator.onChanged = onChanged
        context.coordinator.onEnded = onEnded
        context.coordinator.onCancelled = onCancelled
        context.coordinator.attach(toScrollViewFrom: uiView)
    }

    static func dismantleUIView(_ uiView: MonthDragSurfaceView, coordinator: Coordinator) {
        coordinator.tearDown()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onChanged: (CGFloat) -> Void
        var onEnded: (_ translation: CGFloat, _ velocity: CGFloat) -> Void
        var onCancelled: () -> Void
        let panGesture = UIPanGestureRecognizer()
        weak var surfaceView: UIView?
        private weak var configuredScrollView: UIScrollView?

        init(
            onChanged: @escaping (CGFloat) -> Void,
            onEnded: @escaping (_ translation: CGFloat, _ velocity: CGFloat) -> Void,
            onCancelled: @escaping () -> Void
        ) {
            self.onChanged = onChanged
            self.onEnded = onEnded
            self.onCancelled = onCancelled
            super.init()
            panGesture.addTarget(self, action: #selector(handlePan(_:)))
            panGesture.delegate = self
            panGesture.cancelsTouchesInView = true
        }

        func attach(toScrollViewFrom view: UIView) {
            var ancestor = view.superview
            while let candidate = ancestor {
                if let scrollView = candidate as? UIScrollView {
                    guard configuredScrollView !== scrollView else { return }
                    detach()
                    scrollView.addGestureRecognizer(panGesture)
                    scrollView.panGestureRecognizer.require(toFail: panGesture)
                    configuredScrollView = scrollView
                    return
                }
                ancestor = candidate.superview
            }
        }

        func detach() {
            configuredScrollView?.removeGestureRecognizer(panGesture)
            configuredScrollView = nil
        }

        func tearDown() {
            detach()
            panGesture.removeTarget(self, action: nil)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let panGesture = gestureRecognizer as? UIPanGestureRecognizer,
                  let surfaceView else {
                return false
            }
            let startsOnCalendar = surfaceView.bounds.contains(panGesture.location(in: surfaceView))
            guard startsOnCalendar else { return false }
            let velocity = panGesture.velocity(in: panGesture.view)
            return abs(velocity.x) > abs(velocity.y)
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            let translation = gesture.translation(in: gesture.view).x

            switch gesture.state {
            case .began, .changed:
                onChanged(translation)
            case .ended:
                onEnded(
                    translation,
                    gesture.velocity(in: gesture.view).x
                )
            case .cancelled, .failed:
                onCancelled()
            case .possible:
                break
            @unknown default:
                onCancelled()
            }
        }
    }
}

private final class MonthDragSurfaceView: UIView {
    var didMoveToWindowHandler: (() -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        didMoveToWindowHandler?()
    }
}
