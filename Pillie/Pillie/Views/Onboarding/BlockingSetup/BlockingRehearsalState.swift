//
//  BlockingRehearsalState.swift
//  Pillie
//
//  The whole journey on the open blocking step as one value: three beats, the
//  ask, Apple's refusal, her picks, and the sample garden in front of the way out.
//  Events go in, effects come out. No beat
//  moves on by itself: each waits for her tap or shake. Time enters only as
//  "the exit you asked for has played", so every path runs without a clock.
//

import Foundation

struct BlockingRehearsalState: Equatable {
    var stage: BlockingRehearsalStage? {
        switch position {
        case .unopened: nil
        case .reminder: .reminder
        case .paused: .paused
        case .shake: .shake
        case .ask: .ask
        case .garden: .garden
        case .refused: .refused
        case .picks: .picks
        }
    }

    /// The garden came up from her picks, whose Continue sat where Show me is.
    var gardenFollowsPicks: Bool { position == .garden(before: .picks) }

    /// She has played the beat on screen and its exit is running.
    var isLeavingBeat: Bool {
        switch position {
        case .reminder(.leaving), .paused(.leaving): true
        default: false
        }
    }

    var isRequesting: Bool {
        switch position {
        case .ask(let requesting), .refused(_, let requesting), .picks(let requesting): requesting
        default: false
        }
    }

    var refusal: ScreenTimeRefusal? {
        if case .refused(let refusal, _) = position { return refusal }
        return nil
    }

    var playsShakeClip: Bool {
        position == .shake(.popping) || position == .shake(.popped)
    }

    /// Where her check-in stands on the shake beat. Counted the way Today
    /// counts it: one shake per step of her method's clip.
    var shakeProgress: ShakeProgress? {
        switch position {
        case .shake(.shaking(let shakes)): ShakeProgress(shakes: shakes, total: shakesToCheckIn)
        case .shake(.popping), .shake(.popped): ShakeProgress(shakes: shakesToCheckIn, total: shakesToCheckIn)
        default: nil
        }
    }

    /// The clip has played to the pop.
    var shakeRevealed: Bool { position == .shake(.popped) }

    var listensForShake: Bool {
        if case .shake(.shaking) = position { return true }
        return false
    }

    /// The wait the view should run now. The view sleeps for its duration in a
    /// `.task(id:)` and sends it back with `.timerFired`.
    var timer: BlockingRehearsalTimer? {
        switch position {
        case .reminder(.leaving): .appPressed
        case .paused(.leaving): .coralSpreads
        case .shake(.popped): .settleAfterPop
        case .unopened, .reminder(.waiting), .paused(.waiting), .shake(.shaking), .shake(.popping),
             .ask, .garden, .refused, .picks: nil
        }
    }

    private enum BeatPhase: Equatable {
        case waiting
        case leaving
    }

    private enum ShakePhase: Equatable {
        /// Shakes so far, fewer than her clip needs.
        case shaking(Int)
        /// Every shake is in and the clip plays to the pop.
        case popping
        case popped
    }

    /// Where she goes past the sample garden: on into the practice run when the
    /// garden leads, or one of the two ways off the step.
    private enum Exit: Equatable {
        /// The garden leads (she asked for one), then the step opens as usual.
        case practice
        /// Her picks are saved and onboarding goes on.
        case picks
        /// Reminders only, chosen on the refused screen (with its refusal) or on the ask (nil).
        case remindersOnly(after: ScreenTimeRefusal?)
    }

    private enum Position: Equatable {
        case unopened
        case reminder(BeatPhase)
        case paused(BeatPhase)
        case shake(ShakePhase)
        case ask(requesting: Bool)
        case refused(ScreenTimeRefusal, requesting: Bool)
        case picks(requesting: Bool)
        case garden(before: Exit)
    }

    private var position: Position = .unopened
    private(set) var isAuthorized = false
    private var hasSelection = false
    private var shakesToCheckIn = 1
    private var gardenOn = false
    private var gardenSeen = false
    private var demoSeen = false

    /// The garden still stands in front of the way out.
    private var gardenWaits: Bool { gardenOn && !gardenSeen }

    /// Total: every event is legal in every position. One that does not apply
    /// returns `[]` and changes nothing.
    mutating func handle(_ event: BlockingRehearsalEvent) -> [BlockingRehearsalEffect] {
        switch event {
        case .appeared(let opening):
            guard position == .unopened else { return [] }
            hasSelection = opening.hasSelection
            isAuthorized = opening.isAuthorized
            shakesToCheckIn = max(1, opening.shakesToCheckIn)
            gardenOn = opening.gardenOn
            gardenSeen = opening.gardenSeen
            demoSeen = opening.demoSeen
            #if DEBUG
            if let seed = opening.debugSeed {
                return jump(to: seed)
            }
            #endif
            if opening.gardenLeads, gardenWaits {
                return enter(.garden(before: .practice))
            }
            return enter(openingPosition)

        case .beatControlTapped:
            return play(by: .herTap)

        case .shaken:
            guard case .shake(.shaking(let shakes)) = position else { return [] }
            guard shakes + 1 < shakesToCheckIn else { return play(by: .herShake) }
            position = .shake(.shaking(shakes + 1))
            return [.shakeLanded(ShakeProgress(shakes: shakes + 1, total: shakesToCheckIn))]

        case .greyedAppTapped:
            return position == .paused(.waiting) ? [.nudgePauseCard] : []

        case .shakeClipFinished:
            guard position == .shake(.popping) else { return [] }
            position = .shake(.popped)
            return []

        case .timerFired(let fired):
            guard fired == timer else { return [] }
            switch fired {
            case .appPressed:
                return enter(.paused(.waiting))
            case .coralSpreads:
                return enter(.shake(.shaking(0)))
            case .settleAfterPop:
                demoSeen = true
                return [.persistDemoSeen] + enter(restingPosition)
            }

        case .chooseTapped:
            return requestAccess()

        case .gardenBackTapped:
            guard case .garden(let exit) = position else { return [] }
            switch exit {
            case .practice: return [.leaveBack]
            case .picks: return enter(.picks(requesting: false))
            case .remindersOnly(let refusal?): return enter(.refused(refusal, requesting: false))
            case .remindersOnly(.none): return enter(.ask(requesting: false))
            }

        case .gardenFinished:
            guard case .garden(let exit) = position else { return [] }
            gardenSeen = true
            return [.persistGardenSeen] + leave(by: exit)

        case .continueTapped:
            guard position == .picks(requesting: false) else { return [] }
            return isAuthorized ? leaveOrGarden(by: .picks) : requestAccess()

        case .remindersOnlyTapped:
            switch position {
            case .refused(let refusal, requesting: false):
                return leaveOrGarden(by: .remindersOnly(after: refusal))
            // Once Screen Time is allowed, Apple's prompt is no longer a way to
            // say no, so the ask needs its own.
            case .ask(requesting: false) where isAuthorized:
                return leaveOrGarden(by: .remindersOnly(after: nil))
            default:
                return []
            }

        case .authorizationResolved(let outcome):
            guard isRequesting else { return [] }
            switch outcome {
            case .granted:
                isAuthorized = true
                if case .refused = position {
                    return enter(restingPosition) + [.presentPicker]
                }
                position = restingPosition
                return [.presentPicker]
            case .refused(let refusal):
                isAuthorized = false
                return enter(.refused(refusal, requesting: false))
            }

        case .selectionChanged(let hasSelection):
            self.hasSelection = hasSelection
            switch position {
            case .ask(let requesting) where hasSelection:
                return enter(.picks(requesting: requesting))
            case .picks(let requesting) where !hasSelection:
                return enter(.ask(requesting: requesting))
            default:
                return []
            }

        case .authorizationChanged(let isAuthorized):
            self.isAuthorized = isAuthorized
            return []

        #if DEBUG
        case .debugSeeded(let seed):
            guard position != .unopened else { return [] }
            return jump(to: seed)
        #endif
        }
    }

    #if DEBUG
    private mutating func jump(to seed: BlockingRehearsalDebugSeed) -> [BlockingRehearsalEffect] {
        if seed.accessNotAsked { isAuthorized = false }
        gardenSeen = seed.gardenSeen
        switch seed.stage {
        case .reminder: return enter(.reminder(.waiting))
        case .paused: return enter(.paused(.waiting))
        case .shake: return enter(.shake(.shaking(0)))
        case .ask: return enter(.ask(requesting: false))
        case .garden: return enter(.garden(before: .picks))
        case .refused: return enter(.refused(seed.refusal, requesting: false))
        case .picks: return enter(.picks(requesting: false))
        }
    }
    #endif

    /// The sample garden first while she has not seen it, then the way out she chose.
    private mutating func leaveOrGarden(by exit: Exit) -> [BlockingRehearsalEffect] {
        gardenWaits ? enter(.garden(before: exit)) : leave(by: exit)
    }

    /// Reminders only is reported here, as she leaves, so backing out of the garden reports nothing.
    private mutating func leave(by exit: Exit) -> [BlockingRehearsalEffect] {
        switch exit {
        case .practice:
            return enter(openingPosition)
        case .picks:
            return [.saveAndContinue]
        case .remindersOnly(let refusal):
            return [.report(.choseRemindersOnly(on: refusal == nil ? .ask : .refused)), .useRemindersOnly]
        }
    }

    /// Where the step opens: her picks if she has some, else the practice run,
    /// or the ask once she has played it.
    private var openingPosition: Position {
        if hasSelection { return .picks(requesting: false) }
        return demoSeen ? .ask(requesting: false) : .reminder(.waiting)
    }

    private var restingPosition: Position {
        hasSelection ? .picks(requesting: false) : .ask(requesting: false)
    }

    private mutating func enter(_ next: Position) -> [BlockingRehearsalEffect] {
        position = next
        return stage.map { [.report(.viewed($0))] } ?? []
    }

    private mutating func play(by player: BlockingRehearsalPlayer) -> [BlockingRehearsalEffect] {
        switch position {
        case .reminder(.waiting):
            position = .reminder(.leaving)
            return [.report(.played(.reminder, by: player))]
        case .paused(.waiting):
            position = .paused(.leaving)
            return [.report(.played(.paused, by: player))]
        case .shake(.shaking(let shaken)):
            // A tap fills the count at once, as "Tap to check in instead"
            // does on Today, and lands like the last shake.
            position = .shake(.popping)
            let realShakes = player == .herShake ? shaken + 1 : shaken
            return [
                .shakeLanded(ShakeProgress(shakes: shakesToCheckIn, total: shakesToCheckIn)),
                .report(.played(.shake, by: player, shakes: realShakes)),
            ]
        default:
            return []
        }
    }

    /// "Choose what to pause", "Try again" and "Change" all mean the same
    /// thing: make sure Screen Time is allowed, then open the picker.
    private mutating func requestAccess() -> [BlockingRehearsalEffect] {
        switch position {
        case .ask(requesting: false):
            position = .ask(requesting: true)
            return [.authorize]
        case .picks(requesting: false):
            position = .picks(requesting: true)
            return [.authorize]
        case .refused(let refusal, requesting: false):
            position = .refused(refusal, requesting: true)
            return [.report(.askedAgain), .authorize]
        default:
            return []
        }
    }
}

/// One case per Paper frame (A5 is Apple's alert, so it has none). The
/// garden's own screens are `GardenDemoState`'s.
enum BlockingRehearsalStage: String, CaseIterable, Equatable {
    case reminder
    case paused
    case shake
    case ask
    case garden
    case refused
    case picks

    var isBeat: Bool { self == .reminder || self == .paused || self == .shake }
}

enum BlockingRehearsalBeat: String, CaseIterable, Hashable {
    case reminder
    case paused
    case shake
}

enum BlockingRehearsalPlayer: Hashable {
    case herTap
    case herShake
}

enum ScreenTimeAuthorizationOutcome: Equatable {
    case granted
    case refused(ScreenTimeRefusal)
}

enum BlockingRehearsalTimer: Hashable {
    case appPressed
    case coralSpreads
    case settleAfterPop

    var duration: Duration {
        switch self {
        case .appPressed: .milliseconds(450)
        case .coralSpreads: .milliseconds(500)
        case .settleAfterPop: .milliseconds(500)
        }
    }
}

struct BlockingRehearsalOpening: Equatable {
    var demoSeen: Bool
    var hasSelection: Bool
    var isAuthorized: Bool
    /// How many shakes her method's clip takes to check in on Today.
    var shakesToCheckIn = 1
    /// `GardenSwitch.isOn`.
    var gardenOn = false
    var gardenSeen = false
    /// She asked for a garden, so the sample garden plays before the practice run.
    var gardenLeads = false
    #if DEBUG
    var debugSeed: BlockingRehearsalDebugSeed?
    #endif
}

enum BlockingRehearsalEvent: Equatable {
    case appeared(BlockingRehearsalOpening)

    case beatControlTapped
    case shaken
    case greyedAppTapped
    case shakeClipFinished
    case timerFired(BlockingRehearsalTimer)

    case chooseTapped
    /// Back from the sample garden, to the screen she left it from, or off the
    /// step when the garden led.
    case gardenBackTapped
    /// "Start my garden": out of the step the way she chose before the garden.
    case gardenFinished
    case continueTapped
    case remindersOnlyTapped
    case authorizationResolved(ScreenTimeAuthorizationOutcome)

    case selectionChanged(hasSelection: Bool)
    case authorizationChanged(isAuthorized: Bool)

    #if DEBUG
    case debugSeeded(BlockingRehearsalDebugSeed)
    #endif
}

/// One-shot work for the view to carry out, in order.
enum BlockingRehearsalEffect: Equatable {
    case nudgePauseCard
    /// The same haptic Today plays for this shake.
    case shakeLanded(ShakeProgress)
    case persistDemoSeen
    case persistGardenSeen
    /// Ask Apple, then send the answer back as `.authorizationResolved`.
    case authorize
    case presentPicker
    case saveAndContinue
    case useRemindersOnly
    /// Back off the step, from a garden that led.
    case leaveBack
    case report(BlockingRehearsalSignal)
}

enum BlockingRehearsalSignal: Equatable {
    case viewed(BlockingRehearsalStage)
    /// `shakes` counts the real shakes behind the shake beat, so a tap after
    /// two shakes reports 2.
    case played(BlockingRehearsalBeat, by: BlockingRehearsalPlayer, shakes: Int = 0)
    case askedAgain
    case choseRemindersOnly(on: BlockingRehearsalStage)
}
