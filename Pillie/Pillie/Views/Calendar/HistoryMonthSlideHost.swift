//
//  HistoryMonthSlideHost.swift
//  Pillie
//

import SwiftUI
import UIKit

/// Owns the displayed month, its cached models and the white month card. The
/// strip itself lives in UIKit so a drag does not rebuild the chips, the header
/// or the day slot.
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
    @State private var streak = 0
    @State private var generation = 0
    @State private var lastKey: ReloadKey?
    @State private var pageCache = HistoryMonthPageCache()
    @State private var pagerControl = HistoryMonthPagerControl()
    @State private var selection = HistoryDaySelection()
    /// The selected day's card. Nil shows the month's own slot, today's card in the current month.
    @State private var selectedDay: HistoryDaySlotContent.Day?
    @State private var fold = HistoryFold()
    /// The days under the folded week. Read from the store on reload and as the list nears its end, never in `body`.
    @State private var dayList = HistoryDayListPage(rows: [], next: nil)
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

            HistoryStatChips(done: committed.doneCount, missed: committed.missedCount, breakIn: breakIn)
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
        #if DEBUG || PILLIE_FRAME_PROBE
        .onReceive(NotificationCenter.default.publisher(for: .pillieMeasureNavigateMonth)) { note in
            guard let delta = note.userInfo?["delta"] as? Int else { return }
            pagerControl.navigate(by: delta)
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
            HistoryFoldPanSurface(fold: fold, travel: foldTravel, reduceMotion: foldsWithoutMotion, onNearEnd: loadMoreDays)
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
            if !dayList.rows.isEmpty {
                // The list takes room only once the month is folded; until then it is drawn over the open card's edge.
                Color.clear
                    .frame(height: fold.isFolded ? dayListHeight : 0)
                    .overlay(alignment: .top) {
                        HistoryDayList(rows: dayList.rows, selection: selection, onSelect: selectListDay)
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
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("historyMonthTitle")

            HStack(spacing: 18) {
                chevron(.chevronLeft, delta: -1, faint: committed.isBeforeStart, key: "history.month.previous")
                    .accessibilityIdentifier("historyMonthPrevious")
                chevron(.chevronRight, delta: 1, faint: committed.isCurrent, key: "history.month.next")
                    .accessibilityIdentifier("historyMonthNext")
            }
        }
    }

    private func chevron(_ glyph: PillieIcon.Glyph, delta: Int, faint: Bool, key: String) -> some View {
        Button {
            pagerControl.navigate(by: delta)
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
        HistoryMonthPager(
            displayedMonth: displayedMonth,
            generation: generation,
            makePage: pageView(for:),
            control: pagerControl,
            onCommit: commitMonth,
            onSettle: warmAroundDisplayedMonth,
            constrainedMotion: performanceTier == .constrained,
            reduceMotion: foldsWithoutMotion
        )
        // Every page is laid out at the tallest month, so a page never relayouts;
        // the fold's clip shows only the displayed month's weeks.
        .frame(
            height: HistoryMonthMetrics.tallestWeeksHeight
                + HistoryMonthMetrics.clipOutsetTop + HistoryMonthMetrics.selectionOutset,
            alignment: .top
        )
        .modifier(HistoryFoldWeeksClip(fold: fold, weekCount: committed.weekCount))
        .contentShape(Rectangle())
        .overlay {
            HorizontalMonthDragSurface(
                onChanged: { pagerControl.updateDrag($0) },
                onEnded: { pagerControl.endDrag(translation: $0, velocity: $1) },
                onCancelled: { pagerControl.cancelDrag() }
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .offset(y: -HistoryMonthMetrics.clipOutsetTop)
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
            HistoryMonthPage(model: entry.model, selection: selection, fold: fold, changeAnimation: changeAnimation, onDayTap: tap)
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
                // A day picked from the list can sit in another month; the week row follows it.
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
            } else {
                selection.clear()
            }
            selectedDay = content
        }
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
            pageCache.animateNextChange(of: displayedMonth)
            apply(reloadKey)
        }
    }

    private func commitMonth(_ nextMonth: Date) {
        displayedMonth = nextMonth
        pageCache.cancelChangeAnimation()
        let next = committedMonth(for: nextMonth)
        withAnimation(standardAnimation) {
            committed = next
            clearSelection()
        }
        recordProbeHeight()
    }

    private func committedMonth(for month: Date) -> CommittedMonth {
        let entry = pageCache.entry(for: month, source: source)
        let currentMonth = MonthCursor.monthStart(for: store.today)
        return CommittedMonth(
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
        }
        lastKey = key
        reloadAll()
    }

    /// History opens on the current month, as it always has.
    private func showCurrentMonthIfNeeded() {
        let current = MonthCursor.monthStart(for: store.today)
        guard lastKey != nil, displayedMonth != current else { return }
        displayedMonth = current
        committed = committedMonth(for: current)
        clearSelection()
        recordProbeHeight()
        warmAroundDisplayedMonth()
    }

    private func reloadAll() {
        pageCache.reset()
        generation &+= 1
        committed = committedMonth(for: displayedMonth)
        breakIn = source.daysUntilNextBreak()
        streak = store.currentStreak
        if let date = selection.date {
            selectedDay = source.dayContent(for: date)
            if selectedDay == nil { selection.clear() }
        }
        reloadDayList()
        recordProbeHeight()
        warmAroundDisplayedMonth()
    }

    private static let dayListRun = 30

    /// Keeps as many rows as were loaded, so a correction far down the list does not lose its place.
    private func reloadDayList() {
        guard let start = source.dayListStart else { return }
        dayList = source.dayList(from: start, limit: max(Self.dayListRun, dayList.rows.count))
        if dayList.rows.isEmpty { dayListHeight = 0 }
    }

    private func loadMoreDays() {
        guard let next = dayList.next else { return }
        let more = source.dayList(from: next, limit: Self.dayListRun)
        dayList = HistoryDayListPage(rows: dayList.rows + more.rows, next: more.next)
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
    let today: Date
    /// Today's card reads the reminder time, which a Settings edit changes without touching the records.
    let reminderHour: Int
    let reminderMinute: Int
    let locale: String
}

private struct CommittedMonth: Equatable {
    var title: String
    var weekdays: [String]
    var weekCount: Int
    var doneCount: Int
    var missedCount: Int
    var slot: HistoryDaySlotContent
    var isCurrent: Bool
    var isBeforeStart: Bool

    static let empty = CommittedMonth(
        title: "",
        weekdays: [],
        weekCount: 5,
        doneCount: 0,
        missedCount: 0,
        slot: .today(.init(date: "", title: nil, detail: nil, mark: .pillTile("PackTileActive"), ring: .today, correction: nil)),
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

    /// The next bind of this month animates its cells, once.
    func animateNextChange(of month: Date) {
        changeAnimationMonth = MonthCursor.identity(for: month)
    }

    func cancelChangeAnimation() {
        changeAnimationMonth = nil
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
