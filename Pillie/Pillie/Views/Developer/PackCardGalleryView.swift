#if DEBUG
import SwiftUI

/// `pillie://debug/pack-card`: every pack type and tile state from the Paper board, plus one card to drive the cascade.
/// `?card=a2-late` shows only that Home card, for a one-card screenshot.
struct PackCardGalleryView: View {
    var only: String?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    ForEach(HomeGalleryCard.all.filter { only == nil || $0.id == only }) { card in
                        card.view
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("pack-card-\(card.id)")
                    }
                    if only == nil {
                        InteractivePackCard()
                    }
                    ForEach(only == nil ? GalleryCard.all : []) { card in
                        PackCard(
                            regimen: card.regimen,
                            dayOneWeekday: 2,
                            todayIndex: card.todayIndex,
                            marks: card.marks
                        ) {
                            GalleryTitle(text: card.title)
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("pack-card-\(card.id)")
                    }
                }
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.top, 8)
                .padding(.bottom, PillieTheme.scrollBottomPaddingDefault)
            }
            .background(PillieTheme.bg.ignoresSafeArea())
            .navigationTitle(Text(verbatim: "Pack card"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Text(verbatim: "Done")
                            .font(.pillie(16, weight: .semibold))
                    }
                }
            }
        }
    }
}

private struct InteractivePackCard: View {
    @State private var todayIndex: Int?
    @State private var marks: [Int: PackTileMark] = [:]

    var body: some View {
        VStack(spacing: 12) {
            PackCard(
                regimen: PackRegimen(activeDays: 21, breakDays: 7),
                dayOneWeekday: 2,
                todayIndex: todayIndex,
                marks: marks,
                onSelectDay: { index in
                    marks = [:]
                    todayIndex = index
                }
            ) {
                GalleryTitle(text: "Interactive 21+7")
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("pack-card-interactive")

            HStack(spacing: 8) {
                control("Seal") {
                    todayIndex = nil
                    marks = [:]
                }
                control("Tap 12") {
                    marks = [:]
                    todayIndex = 11
                }
                control("Tap 5") {
                    marks = [:]
                    todayIndex = 4
                }
                control("Log today") {
                    guard let todayIndex else { return }
                    marks[todayIndex] = .taken
                }
            }
        }
    }

    private func control(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.pillie(14, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(Capsule().fill(PillieTheme.cardWhite))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("pack-card-control-\(title.lowercased().replacingOccurrences(of: " ", with: "-"))")
    }
}

private struct GalleryTitle: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(.pillie(16, weight: .bold))
            .foregroundStyle(PillieTheme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GalleryCard: Identifiable {
    let id: String
    let title: String
    let regimen: PackRegimen
    let todayIndex: Int?
    var marks: [Int: PackTileMark] = [:]

    private static let twentyOneSeven = PackRegimen(activeDays: 21, breakDays: 7)

    static let all: [GalleryCard] = [
        GalleryCard(id: "21-7-due", title: "21+7 · due today, pill 12", regimen: twentyOneSeven, todayIndex: 11),
        GalleryCard(
            id: "21-7-taken", title: "21+7 · taken today", regimen: twentyOneSeven, todayIndex: 11,
            marks: [11: .taken]
        ),
        GalleryCard(
            id: "21-7-late", title: "21+7 · late", regimen: twentyOneSeven, todayIndex: 11, marks: [11: .late]
        ),
        GalleryCard(
            id: "21-7-missed", title: "21+7 · pill 11 missed, today 12", regimen: twentyOneSeven, todayIndex: 11,
            marks: [10: .missed]
        ),
        GalleryCard(id: "21-7-sugar", title: "21+7 · sugar week, today 24", regimen: twentyOneSeven, todayIndex: 23),
        GalleryCard(
            id: "21-only-break", title: "21 only · break day 2",
            regimen: PackRegimen(activeDays: 21, breakDays: 7, breakKind: .noPills), todayIndex: 22
        ),
        GalleryCard(
            id: "24-4-last", title: "24+4 · last active pill", regimen: PackRegimen(activeDays: 24, breakDays: 4),
            todayIndex: 23
        ),
        GalleryCard(
            id: "26-2-sugar", title: "26+2 · sugar pill 1", regimen: PackRegimen(activeDays: 26, breakDays: 2),
            todayIndex: 26
        ),
        GalleryCard(
            id: "every-day", title: "Every day · pill 1", regimen: PackRegimen(activeDays: 28, breakDays: 0),
            todayIndex: 0
        ),
        GalleryCard(
            id: "21-4-break", title: "21+4 · break day 2",
            regimen: PackRegimen(activeDays: 21, breakDays: 4, breakKind: .noPills), todayIndex: 22
        ),
        GalleryCard(
            id: "88-3", title: "Custom 88+3 · today 40", regimen: PackRegimen(activeDays: 88, breakDays: 3),
            todayIndex: 39
        ),
        GalleryCard(id: "21-7-finished", title: "21+7 · finished", regimen: twentyOneSeven, todayIndex: 28),
    ]
}

/// Home's A2 card in every state colour (ENG-263, ENG-265), with its header and footer
/// resolved by `HomePackProgress` as Home does. "375" is the due card at an iPhone SE's
/// width, for checking it on a 402 wide simulator.
private struct HomeGalleryCard: Identifiable {
    let id: String
    let caption: String
    let tone: HomeCardTone
    let progress: HomePackProgress
    var dueTag: HomeDueTag = .due
    var take: HomeTakeAction? = .take(requiresShakeConfirm: false)
    var width: CGFloat?

    private static let twentyEight = PackRegimen(activeDays: 21, breakDays: 7)
    private static let twentyOneOnly = PackRegimen(activeDays: 21, breakDays: 7, breakKind: .noPills)
    /// The board's misses: pills 4 and 10.
    private static let boardMisses: Set<Int> = [3, 9]
    private static let reminderTime = SettingsPresentation.time(hour: 8, minute: 0)

    private static func progress(
        _ regimen: PackRegimen,
        day: Int,
        taken: Bool = false,
        missed: Set<Int> = boardMisses,
        late: Bool = false
    ) -> HomePackProgress {
        let now = Date()
        return HomePackProgress(
            regimen: regimen,
            elapsedDays: day,
            isTodayTaken: taken,
            missedDays: missed,
            lateUntil: late ? Calendar.current.date(byAdding: .day, value: 1, to: now) : nil,
            today: now,
            now: now,
            calendar: .current
        )
    }

    static let all: [HomeGalleryCard] = [
        HomeGalleryCard(id: "a2-due", caption: "Due · pill 17 of 28", tone: .due, progress: progress(twentyEight, day: 16)),
        HomeGalleryCard(id: "a2-due-375", caption: "Due · 375 wide", tone: .due, progress: progress(twentyEight, day: 16), width: 335),
        HomeGalleryCard(id: "a2-late", caption: "Late", tone: .late, progress: progress(twentyEight, day: 16, late: true)),
        HomeGalleryCard(id: "a2-missed", caption: "Missed yesterday", tone: .due, progress: progress(twentyEight, day: 16, missed: boardMisses.union([15]))),
        HomeGalleryCard(id: "a2-taken", caption: "Taken", tone: .done, progress: progress(twentyEight, day: 16, taken: true), take: .undo),
        HomeGalleryCard(id: "a2-sugar", caption: "Sugar pill day", tone: .due, progress: progress(twentyEight, day: 23)),
        HomeGalleryCard(id: "a2-break", caption: "Break day", tone: .rest, progress: progress(twentyOneOnly, day: 23), take: nil),
        HomeGalleryCard(id: "a2-last-taken", caption: "Taken · last pill before a week off", tone: .done, progress: progress(twentyOneOnly, day: 20, taken: true), take: .undo),
        HomeGalleryCard(id: "a2-new-pack", caption: "New pack day · one tap", tone: .due, progress: progress(twentyEight, day: 0, missed: []), take: .startPackAndTake),
        HomeGalleryCard(id: "a2-first-reminder", caption: "Day one · first reminder", tone: .due, progress: progress(twentyEight, day: 0, missed: []), dueTag: .firstReminder),
        HomeGalleryCard(id: "a2-due-today", caption: "Day one · due today", tone: .due, progress: progress(twentyEight, day: 8, missed: []), dueTag: .dueToday),
        HomeGalleryCard(id: "a2-21-only", caption: "21 then a week off", tone: .due, progress: progress(twentyOneOnly, day: 16)),
        HomeGalleryCard(id: "a2-24-4", caption: "24 + 4", tone: .due, progress: progress(PackRegimen(activeDays: 24, breakDays: 4), day: 16)),
        HomeGalleryCard(id: "a2-long", caption: "Long 84 + 7 · pill 38", tone: .due, progress: progress(PackRegimen(activeDays: 84, breakDays: 7, breakKind: .noPills), day: 37)),
    ]

    @ViewBuilder
    var view: some View {
        VStack(alignment: .leading, spacing: 8) {
            GalleryTitle(text: caption)
            PackCard(regimen: progress.regimen, dayOneWeekday: 1, todayIndex: progress.todayIndex, marks: progress.marks) {
                HomePackHeader(
                    title: progress.title(locale: PillieLocalization.appLocale),
                    line: progress.line(
                        dueTag: dueTag,
                        reminderTime: Self.reminderTime,
                        takenTime: SettingsPresentation.time(hour: 8, minute: 2),
                        locale: PillieLocalization.appLocale
                    ),
                    onExplainLate: tone == .late ? {} : nil,
                    onChangeType: {},
                    onStartNew: {}
                )
            } footer: {
                if let take {
                    HomeTakeFooter(action: take, label: label(take), onTake: { _ in })
                }
            }
            .environment(\.packCardSurface, tone.surface)
            .frame(width: width)
        }
    }

    private func label(_ take: HomeTakeAction) -> String {
        if take == .undo { return progress.nextNote(reminderTime: Self.reminderTime, locale: PillieLocalization.appLocale) }
        let day = progress.regimen.day(atIndex: min(progress.elapsedDays, progress.regimen.totalDays - 1))
        if day.kind == .sugarPill {
            return PillieLocalization.formatted("home.pack.take_sugar_pill", arguments: day.number - progress.regimen.activeDays)
        }
        return PillieLocalization.formatted("home.pack.take_pill", arguments: day.pillNumber ?? day.number)
    }
}
#endif
