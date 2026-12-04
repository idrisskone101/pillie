//
//  OnboardingQuestion.swift
//  Pillie
//
//  One onboarding question as data: what it asks, the choices, and whether one
//  tap answers it (tap and go) or she picks several and taps Continue.
//  `OnboardingQuestionView` draws every question from this shape.
//

import CoreGraphics

struct OnboardingQuestion<ID: Hashable & RawRepresentable> where ID.RawValue == String {
    enum Answering: Equatable {
        /// One tap picks the answer and moves on.
        case tapAndGo
        /// Checkboxes, then a Continue button once anything is picked.
        case pickSeveral(continueTitle: String)
    }

    /// Prefix of the screen's and each card's accessibility identifier.
    let key: String
    let title: String
    let subtitle: String
    let choices: [OnboardingChoice<ID>]
    var answering: Answering = .tapAndGo
    var footer: String? = nil
    var skipTitle: String? = nil

    var visibleCopy: [String] {
        var copy = [title, subtitle]
        copy += choices.flatMap { [$0.title, $0.subtitle].compactMap { $0 } }
        if case .pickSeveral(let continueTitle) = answering { copy.append(continueTitle) }
        copy += [footer, skipTitle].compactMap { $0 }
        return copy
    }

    func cardIdentifier(_ id: ID) -> String {
        "\(key).\(id.rawValue)"
    }
}

struct OnboardingChoice<ID: Hashable>: Identifiable {
    struct Icon: Equatable {
        let imageName: String
        let size: CGFloat
    }

    let id: ID
    let title: String
    var subtitle: String? = nil
    var icon: Icon? = nil
}

/// What a tap on a card does. A value type so tap and go is testable without
/// hosting the view.
struct OnboardingChoiceSelection<ID: Hashable>: Equatable {
    enum Tap: Equatable {
        /// The screen is already moving on.
        case ignored
        /// A pick-several card changed.
        case toggled
        /// A tap-and-go answer: hold briefly, then move on with it.
        case answered(ID)
    }

    let picksSeveral: Bool
    private(set) var picked: Set<ID>
    private(set) var answer: ID?

    init(picksSeveral: Bool, picked: Set<ID> = []) {
        self.picksSeveral = picksSeveral
        self.picked = picked
    }

    var canContinue: Bool { !picked.isEmpty }

    /// During the hold after a tap-and-go answer, the other cards step back.
    func stepsBack(_ id: ID) -> Bool {
        answer.map { $0 != id } ?? false
    }

    mutating func tap(_ id: ID) -> Tap {
        guard answer == nil else { return .ignored }
        guard picksSeveral else {
            picked = [id]
            answer = id
            return .answered(id)
        }
        if picked.contains(id) {
            picked.remove(id)
        } else {
            picked.insert(id)
        }
        return .toggled
    }
}
