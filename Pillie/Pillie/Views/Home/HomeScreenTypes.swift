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
    /// "The apps you chose stay paused until you check in", under the card.
    let showsBlockingLine: Bool

    init(
        streak: Int,
        strip: HomeStrip?,
        card: HomeCard,
        tone: HomeCardTone,
        showsBlockingLine: Bool
    ) {
        self.streak = streak > 0 ? streak : nil
        self.strip = strip
        self.card = card
        self.tone = tone
        self.showsBlockingLine = showsBlockingLine
    }
}

/// What sits in the slot above the card. Home shows one at a time.
enum HomeStrip: Equatable {
    /// Notifications were refused before the first reminder (`FirstReminderHandoff.remindersOff`).
    case remindersOff
    case plusSetup(PlusSetupProgress)
    case protectionOff(ProtectionOffCardContent)
    case blockingSetup(BlockingStatusCardContent)
    case refill
    case reviewPrompt(ReviewPromptCardContent)

    /// The first strip that applies. The argument order is the priority order.
    static func first(
        remindersOff: Bool,
        plusSetup: PlusSetupProgress?,
        protectionOff: ProtectionOffCardContent?,
        blockingSetup: BlockingStatusCardContent?,
        refill: Bool,
        reviewPrompt: @autoclosure () -> ReviewPromptCardContent?
    ) -> HomeStrip? {
        if remindersOff { return .remindersOff }
        if let plusSetup { return .plusSetup(plusSetup) }
        if let protectionOff { return .protectionOff(protectionOff) }
        if let blockingSetup { return .blockingSetup(blockingSetup) }
        if refill { return .refill }
        return reviewPrompt().map { .reviewPrompt($0) }
    }

    /// What a strip asks Home to do. Home owns the sheets and covers they open.
    enum Action: Equatable {
        case openPlusSetup
        case protectionOffPrimary
        case blockingSetupPrimary
        case blockingSetupDismiss
        case refill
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
            PackCardSurface(fill: PillieTheme.coral, shadow: Color(hex: "F08C86").opacity(0.28))
        case .late:
            PackCardSurface(fill: PillieTheme.lateAmber, shadow: PillieTheme.amber.opacity(0.4))
        case .done:
            PackCardSurface(fill: PillieTheme.sage, shadow: .clear)
        case .rest:
            PackCardSurface(fill: PillieTheme.breakLavender, shadow: .clear)
        }
    }
}
