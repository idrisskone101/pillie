#if DEBUG
import SwiftUI

/// `pillie://debug/countdown-card`: the 14 patch and ring states from the ENG-249 board, on its
/// dates (Tuesday, November 17, 8:00 AM reminder). `?card=patch-late` shows only that card, 350 pt
/// wide like the board, for a one-card screenshot.
struct CountdownCardGalleryView: View {
    var only: String?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(GalleryCard.all.filter { only == nil || $0.id == only }) { card in
                        if only == nil {
                            Text(verbatim: card.caption)
                                .font(.pillie(15, weight: .bold))
                                .foregroundStyle(PillieTheme.textPrimary)
                                .padding(.top, 8)
                        }
                        CountdownCard(
                            progress: card.progress,
                            reminderTime: "8:00 AM",
                            take: card.take,
                            onExplainLate: card.progress.dial == .late ? {} : nil
                        ) {
                            HomePackMenuLabel()
                        }
                        .frame(width: only == nil ? nil : 350)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("countdown-card-\(card.id)")
                    }
                }
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.top, only == nil ? 0 : 24)
                .padding(.bottom, PillieTheme.scrollBottomPaddingDefault)
            }
            .background(PillieTheme.bg.ignoresSafeArea())
            .navigationTitle(Text(verbatim: "Countdown card"))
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

private struct GalleryCard: Identifiable {
    let id: String
    let caption: String
    let progress: HomeCountdownProgress

    /// What Home's button would do in this state.
    var take: HomeTakeAction? {
        switch progress.state {
        case .due, .late, .missed: .take(requiresShakeConfirm: false)
        case .newCycleDue: .startPackAndTake
        case .logged: .undo
        case .wearing, .offWeek: nil
        }
    }

    private static let calendar = Calendar.current
    private static let today = calendar.startOfDay(for: calendar.date(from: DateComponents(year: 2026, month: 11, day: 17))!)
    private static let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: today)!
    private static let deadline = calendar.date(byAdding: .hour, value: 20, to: noon)!

    private static func card(
        _ id: String,
        _ caption: String,
        _ method: RoutineDialMethod,
        day: Int,
        taken: Bool = false,
        late: Bool = false,
        misses: [Int: HomeCountdownProgress.Miss] = [:]
    ) -> GalleryCard {
        GalleryCard(
            id: id,
            caption: caption,
            progress: HomeCountdownProgress(
                method: method,
                cycleDay: day,
                isTodayTaken: taken,
                standing: late ? .late(until: deadline) : .upcoming,
                misses: misses,
                reminderHour: 8,
                reminderMinute: 0,
                today: today,
                now: noon,
                calendar: calendar
            )
        )
    }

    static let all: [GalleryCard] = [
        card("patch-on", "Patch on, nothing to do", .patch, day: 11),
        card("patch-change", "Change day", .patch, day: 15),
        card("patch-late", "Late", .patch, day: 15, late: true),
        card("patch-changed", "Changed", .patch, day: 15, taken: true),
        card("patch-take-off", "Take-off day", .patch, day: 22),
        card("patch-free", "Patch-free week", .patch, day: 24),
        card("patch-new-pack", "New pack day", .patch, day: 29),
        card("patch-overdue", "Overdue", .patch, day: 16, misses: [15: .pending]),
        card("ring-in", "Ring in, nothing to do", .ring, day: 10),
        card("ring-out", "Out day", .ring, day: 22),
        card("ring-late", "Late", .ring, day: 22, late: true),
        card("ring-logged", "Ring in, logged", .ring, day: 1, taken: true),
        card("ring-free", "Ring-free week", .ring, day: 24),
        card("ring-new", "New ring day", .ring, day: 29),
    ]
}
#endif
