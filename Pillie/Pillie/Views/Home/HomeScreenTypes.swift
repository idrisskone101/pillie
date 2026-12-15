//
//  HomeScreenTypes.swift
//  Pillie
//

import SwiftUI

/// Everything Home's A2 frame shows, resolved once per render. Later Home
/// tickets add cases to these types instead of new flags on `HomeView`.
struct HomeScreenState: Equatable {
    /// Nil at zero: the streak chip appears with the first check-in (ENG-256).
    let streak: Int?
    /// The one strip in the slot above the card, if any applies.
    let strip: HomeStrip?
    let card: HomeCard
    let tone: HomeCardTone
    /// The line under the card. Nil without Plus, picked apps or Screen Time access.
    let blockingLine: HomeBlockingLineState?
    /// The pill card's button under the pack. Nil when there is nothing to do.
    let take: HomeTakeAction?
    /// What the white tag on a due pill card says.
    let dueTag: HomeDueTag

    init(
        streak: Int,
        strip: HomeStrip?,
        card: HomeCard,
        tone: HomeCardTone,
        blockingLine: HomeBlockingLineState?,
        take: HomeTakeAction? = nil,
        dueTag: HomeDueTag = .due
    ) {
        self.streak = streak > 0 ? streak : nil
        self.strip = strip
        self.card = card
        self.tone = tone
        self.blockingLine = blockingLine
        self.take = take
        self.dueTag = dueTag
    }
}

/// What the line under Home's card says about app blocking.
enum HomeBlockingLineState: Equatable {
    /// "4 apps and 2 categories / stay paused until you check in".
    case on
    /// Apps are picked and the switch is off: "App blocking / Off".
    case off

    /// `blockingEnabled` outlives Plus, so the line needs access too. Without picked apps
    /// or Screen Time access the setup strip speaks instead.
    static func resolve(hasPlusAccess: Bool, hasAppsSelected: Bool, isAuthorized: Bool, isEnabled: Bool) -> Self? {
        guard hasPlusAccess, hasAppsSelected, isAuthorized else { return nil }
        return isEnabled ? .on : .off
    }
}

/// The dark button under the pill pack (ENG-263), and what tapping it does.
enum HomeTakeAction: Equatable {
    /// "Take pill N": the shake screen, or the log at once.
    case take(requiresShakeConfirm: Bool)
    /// The day after a pack ends: "Take pill 1" starts the new pack and takes the pill (ENG-256).
    case startPackAndTake
    /// Taken today: the sage card's "Next one tomorrow" line with Undo (ENG-265).
    case undo

    init?(_ state: TodayActionState) {
        switch state {
        case .dueAction(_, let requiresShakeConfirm), .dueActionAwaitingFirstReminder(_, let requiresShakeConfirm):
            self = .take(requiresShakeConfirm: requiresShakeConfirm)
        case .refillDue:
            self = .startPackAndTake
        case .completed:
            self = .undo
        case .noActionDue:
            return nil
        }
    }

    /// The tile that does this when tapped: today's pill while it is still to take. Once taken
    /// the action is `.undo`, which no tile does, so a stray tap on the pack never undoes a check-in.
    func tileIndex(in layout: PackCardLayout) -> Int? {
        guard self != .undo, let today = layout.todayIndex, today < layout.totalDays else { return nil }
        return today
    }
}

/// The white tag under the title of a due pill card (ENG-263, ENG-256).
enum HomeDueTag: Equatable {
    /// "Due 8:00 AM".
    case due
    /// Setup ended after today's reminder: the first day is never late.
    case dueToday
    /// Until the first reminder goes out: the bell and "First reminder 8:00 AM".
    case firstReminder
    /// A new pack was due and the card is asking about it (ENG-320, board 4E): "Was due
    /// yesterday" stands in for the time. `NewPackNoteContent` writes the words.
    case wasDue(String)

    static func resolve(awaitsFirstReminder: Bool, startedAfterReminder: Bool) -> HomeDueTag {
        if awaitsFirstReminder { return .firstReminder }
        return startedAfterReminder ? .dueToday : .due
    }
}

/// What sits in the slot above the card. Home shows one at a time, in the
/// order of the cases (ENG-264, board "A2 · States and modules").
enum HomeStrip: Equatable {
    /// Notifications were refused before the first reminder (`FirstReminderHandoff.remindersOff`).
    case remindersOff
    /// The phone changed time zone and the reminder kept its moment.
    case reminderTravel(ReminderTravelNotice)
    case earlyGift(EarlyGiftHomeContent)
    case plusSetup(PlusSetupProgress)
    case blockingSetup(BlockingStatusCardContent)
    /// Plus ended with apps still picked.
    case protectionOff(ProtectionOffCardContent)
    case reviewPrompt(ReviewPromptCardContent)

    /// The first strip that applies. The argument order is the priority order.
    /// The first reminder is not a strip: it lives in the card's tag (ENG-256).
    static func first(
        remindersOff: Bool,
        reminderTravel: ReminderTravelNotice? = nil,
        earlyGift: EarlyGiftHomeContent? = nil,
        plusSetup: PlusSetupProgress?,
        blockingSetup: BlockingStatusCardContent?,
        protectionOff: ProtectionOffCardContent?,
        reviewPrompt: @autoclosure () -> ReviewPromptCardContent?
    ) -> HomeStrip? {
        if remindersOff { return .remindersOff }
        if let reminderTravel { return .reminderTravel(reminderTravel) }
        if let earlyGift { return .earlyGift(earlyGift) }
        if let plusSetup { return .plusSetup(plusSetup) }
        if let blockingSetup { return .blockingSetup(blockingSetup) }
        if let protectionOff { return .protectionOff(protectionOff) }
        return reviewPrompt().map { .reviewPrompt($0) }
    }

    /// What a strip asks Home to do. Home owns the sheets and covers they open.
    enum Action: Equatable {
        case openReminderTravel
        case reminderTravelDismiss
        case openEarlyGift
        case openPlusSetup
        case protectionOffPrimary
        case blockingSetupPrimary
        case blockingSetupDismiss
        case reviewPositive
        case reviewNegative
        case reviewDismiss
        case reviewShown
    }
}

/// The card in the middle of Home: the pill pack, or the patch or ring countdown.
enum HomeCard: Equatable {
    case pack
    case countdown(RoutineDialMethod)

    init(method: ContraceptiveMethod) {
        self = RoutineDialMethod(method).map(Self.countdown) ?? .pack
    }
}

/// The card's colour is the state (A2 · States and modules).
enum HomeCardTone: Equatable {
    /// Something to take: coral.
    case due
    /// Past the reminder: amber.
    case late
    /// Taken, or a wearing day with nothing to do: sage.
    case done
    /// A break with nothing to take: lavender.
    case rest

    static func resolve(
        isDone: Bool,
        isRefillDue: Bool,
        hasDueAction: Bool,
        isLate: Bool,
        isBreak: Bool
    ) -> HomeCardTone {
        if isDone { return .done }
        if isRefillDue { return .due }
        if hasDueAction { return isLate ? .late : .due }
        return isBreak ? .rest : .done
    }

    /// Fill and shadow from the Paper cards. Only the coral and amber cards cast a tinted shadow.
    var surface: PackCardSurface {
        switch self {
        case .due:
            PackCardSurface(fill: PillieTheme.coral, shadow: Color(hex: "F08C86").opacity(0.28), palette: palette)
        case .late:
            PackCardSurface(fill: PillieTheme.lateAmber, shadow: PillieTheme.amber.opacity(0.4), palette: palette)
        case .done:
            PackCardSurface(fill: PillieTheme.sage, shadow: .clear, palette: palette)
        case .rest:
            PackCardSurface(fill: PillieTheme.breakLavender, shadow: .clear, palette: palette)
        }
    }

    /// The pack's colours on this card (A2 · States and modules). Late shares the
    /// due card's pack; only the surface and the header change.
    var palette: PackCardPalette {
        switch self {
        case .due, .late:
            PackCardPalette()
        case .done:
            // No board draws a week off on the sage card; the dash is the lavender
            // card's `#B5ADD3` moved to sage.
            PackCardPalette(subtitle: PillieTheme.IconTone.sage.line, breakAhead: Color(hex: "B9C9B8"))
        case .rest:
            PackCardPalette(subtitle: PillieTheme.breakLavenderText, breakAhead: Color(hex: "B5ADD3"))
        }
    }

    /// How the card moves from one colour to the next (ENG-251, MOTION.md). Coral going
    /// amber happens on its own, so it drifts; every other change is the standard one.
    /// Check-in's sage wash belongs to the shake screen's return (ENG-266).
    static func change(from old: HomeCardTone, to new: HomeCardTone) -> PillieMotion.Semantic {
        old == .due && new == .late ? .drift : .standard
    }
}
