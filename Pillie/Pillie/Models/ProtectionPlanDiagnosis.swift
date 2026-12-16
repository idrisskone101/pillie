//
//  ProtectionPlanDiagnosis.swift
//  Pillie
//
//  The deep, UI-free core of the Personalized Diagnosis screen (PRD #72, issue
//  #78). The user's committed calibration answers are turned into a Draft Pill
//  Protection Plan: a deterministic Primary Distraction, a short protected-apps
//  list, and method-aware, privacy-safe copy.
//
//  Everything here is a pure value type so the derivation and copy are fully
//  unit-testable without any reference-type / main-actor deinit hazards. The view
//  assembles the inputs from `PillStore` + the onboarding model and hands them to
//  `ProtectionPlanDiagnosis`, which carries the test coverage.
//

import Foundation

/// The Draft Pill Protection Plan copy, built from the derived plan + the user's
/// method and Due Action Time. A pure value type — all strings are deterministic
/// and method-aware (never leaking pill wording into a Patch or Ring plan).
struct ProtectionPlanDiagnosis: Equatable {
    let primaryDistraction: PrimaryDistraction
    let protectedApps: [DistractionApp]
    let method: ContraceptiveMethod
    /// Pre-formatted Due Action Time, e.g. "8:00 AM".
    let dueActionTimeText: String
    /// What she wants most from Pillie. Its line leads the plan.
    let help: OnboardingHelp?
    /// Extra committed answers, surfaced as "we read your answers" chips during the
    /// analyzing beat. They reflect the user's own selections — never invented.
    let distractionChoices: Set<DistractionChoice>
    let locale: Locale

    init(
        primaryDistraction: PrimaryDistraction,
        protectedApps: [DistractionApp],
        method: ContraceptiveMethod,
        dueActionTimeText: String,
        help: OnboardingHelp?,
        distractionChoices: Set<DistractionChoice> = [],
        locale: Locale = PillieLocalization.appLocale
    ) {
        self.primaryDistraction = primaryDistraction
        self.protectedApps = protectedApps
        self.method = method
        self.dueActionTimeText = dueActionTimeText
        self.help = help
        self.distractionChoices = distractionChoices
        self.locale = locale
    }

    /// The capitalised method word used in the plan name.
    private var planWord: String {
        method.localizedTitle(locale: locale)
    }

    /// Lowercase method word for in-sentence headlines, e.g. "pill" in
    /// "Your pill plan is ready." Stays method-aware (never leaks pill into patch/ring).
    var methodWord: String { planWord.lowercased() }

    var headline: String {
        PillieLocalization.string("onboarding.plan.title", locale: locale)
    }

    /// The personalised one-liner under the headline. Names the app + Due Action Time
    /// when a specific distraction was identified; frames apps broadly otherwise.
    var leadLine: String {
        PillieLocalization.string("onboarding.plan.subtitle", locale: locale)
    }

    /// "Main risk" card value.
    var mainRiskValue: String {
        primaryDistraction.isSpecific
            ? primaryDistraction.localizedDisplayName(locale: locale)
            : PillieLocalization.string("onboarding.plan.main_risk.generic", locale: locale)
    }

    /// "Window" card value — the Due Action Time.
    var windowValue: String { dueActionTimeText }

    /// "Protection" card value.
    var protectionModeValue: String {
        PillieLocalization.string("onboarding.plan.support", locale: locale)
    }

    /// The protected-apps summary line. Falls back to a broad phrase when no concrete
    /// app was chosen, so the plan never reads as empty.
    var protectedAppsLabel: String {
        guard !protectedApps.isEmpty else {
            return PillieLocalization.string("onboarding.blocking_setup.title", locale: locale)
        }
        return protectedApps
            .map { $0.localizedDisplayName(locale: locale) }
            .joined(separator: ", ")
    }

    /// A generic, method-aware description of the core lock mechanism that stands on
    /// its own — independent of any specific apps the user named. Used by the plan's
    /// app-lock card so the reveal still communicates "your distracting apps stay
    /// locked until you check in" even when no app list was ever collected.
    var lockMechanismSummary: String {
        PillieLocalization.string("onboarding.blocking_setup.subtitle", locale: locale)
    }

    /// The signals Pillie "detected" from the calibration, shown as chips during the
    /// analyzing beat. Drawn from the user's own answers — the primary distraction,
    /// Due Action Time, and their specific habits — so the plan reads as
    /// built from what they told us. Deduped and capped so the scan stays readable.
    var detectedSignals: [String] {
        var raw: [String] = [mainRiskValue, windowValue]
        raw.append(contentsOf: distractionChoices.map { $0.localizedTitle(locale: locale) })

        var seen = Set<String>()
        var unique: [String] = []
        for chip in raw where seen.insert(chip).inserted {
            unique.append(chip)
        }
        return Array(unique.prefix(6))
    }

    /// What the plan *does*, in Pillie's voice: warm and plain-spoken, free of fake
    /// stats, specific app names (no trademark snags), em dashes, and mechanism claims
    /// the app doesn't honor. Her pick from "How can Pillie help you?" leads, once.
    var strategyPoints: [String] {
        let points = [
            help?.planLead(locale: locale),
            PillieLocalization.string("onboarding.plan.subtitle", locale: locale),
            PillieLocalization.string("onboarding.blocking_setup.subtitle", locale: locale),
            PillieLocalization.string("onboarding.plan.disclaimer", locale: locale),
        ].compactMap { $0 }
        var seen = Set<String>()
        return points.filter { seen.insert($0).inserted }
    }

    /// Honest framing: this is an editable draft, not a committed configuration.
    var disclaimer: String {
        PillieLocalization.string("onboarding.plan.disclaimer", locale: locale)
    }

    /// Every user-visible string, for safe-copy assertions and accessibility.
    var visibleCopy: [String] {
        [headline, leadLine, mainRiskValue, windowValue, protectionModeValue, protectedAppsLabel, lockMechanismSummary, disclaimer]
            + detectedSignals + strategyPoints
    }
}

/// A canonical, named distracting app Pillie can surface by name in the plan. Both
/// `DistractionChoice` and `DraftBlockedAppChoice` app answers map onto this single
/// vocabulary so the derivation has one priority order to reason about.
///
/// Declaration order *is* the canonical priority (scroll-first apps outrank
/// Messages), so a tie always resolves the same way.
enum DistractionApp: String, CaseIterable, Equatable {
    case tiktok
    case instagram
    case snapchat
    case youtube
    case x
    case messages

    var displayName: String {
        localizedDisplayName()
    }

    func localizedDisplayName(locale: Locale = PillieLocalization.appLocale) -> String {
        switch self {
        case .tiktok: return "TikTok"
        case .instagram: return "Instagram"
        case .snapchat: return "Snapchat"
        case .youtube: return "YouTube"
        case .x: return "X"
        case .messages:
            return PillieLocalization.string(
                "onboarding.personalise.choice.messages",
                locale: locale
            )
        }
    }

    /// A generic, App-Store-safe icon from the set, never a brand mark, chosen to
    /// evoke each app's category and to stay distinct from its neighbours on the
    /// protected-apps row.
    var icon: PillieIcon.Glyph {
        switch self {
        case .tiktok: .music
        case .instagram: .photo
        case .snapchat: .camera
        case .youtube: .play
        case .x: .hash
        case .messages: .chat
        }
    }
}

/// The single most specific distraction surfaced in the Draft Pill Protection Plan,
/// or a safe generic fallback when the user only gave broad / non-app answers
/// (categories, "It just slips my mind", Other, or nothing).
enum PrimaryDistraction: Equatable {
    case app(DistractionApp)
    case generic

    /// User-facing name. The generic fallback reads naturally inside a sentence.
    var displayName: String {
        localizedDisplayName()
    }

    func localizedDisplayName(locale: Locale = PillieLocalization.appLocale) -> String {
        switch self {
        case .app(let app): return app.localizedDisplayName(locale: locale)
        case .generic:
            return PillieLocalization.string("onboarding.plan.main_risk.generic", locale: locale)
        }
    }

    /// Whether a concrete app was identified (vs. the generic fallback).
    var isSpecific: Bool {
        if case .app = self { return true }
        return false
    }
}

/// Deterministic derivation from the committed calibration answers. Pure functions,
/// no stored state — the same answers always produce the same plan.
enum ProtectionPlanDiagnosisEngine {
    /// The user's Primary Distraction. The "which apps should Pillie block" answer
    /// (`draftBlockedApps`) is the most direct signal, so a named app there wins;
    /// otherwise a named app from Distraction Choices is used; otherwise we fall back
    /// to the safe generic framing.
    static func primaryDistraction(
        distractionChoices: Set<DistractionChoice>,
        draftBlockedApps: Set<DraftBlockedAppChoice>
    ) -> PrimaryDistraction {
        if let top = canonical(namedApps(in: draftBlockedApps)).first {
            return .app(top)
        }
        if let top = canonical(namedApps(in: distractionChoices)).first {
            return .app(top)
        }
        return .generic
    }

    /// A short, canonical-ordered, de-duplicated list of named apps to show as
    /// "Protected apps" tiles (and on the Mechanism Proof). Drawn from both answers,
    /// capped so the reveal stays scannable. Empty when no concrete app was chosen.
    static func protectedApps(
        distractionChoices: Set<DistractionChoice>,
        draftBlockedApps: Set<DraftBlockedAppChoice>
    ) -> [DistractionApp] {
        let mentioned = Set(namedApps(in: draftBlockedApps) + namedApps(in: distractionChoices))
        return Array(canonical(mentioned).prefix(3))
    }

    // MARK: - Mapping onto the canonical vocabulary

    private static func namedApps(in choices: Set<DistractionChoice>) -> [DistractionApp] {
        choices.compactMap { choice in
            switch choice {
            case .tiktok: return .tiktok
            case .instagram: return .instagram
            case .youtube: return .youtube
            case .messages: return .messages
            case .snooze, .busy, .forget, .other: return nil
            }
        }
    }

    private static func namedApps(in choices: Set<DraftBlockedAppChoice>) -> [DistractionApp] {
        choices.compactMap { choice in
            switch choice {
            case .tiktok: return .tiktok
            case .instagram: return .instagram
            case .youtube: return .youtube
            case .x: return .x
            case .snapchat: return .snapchat
            case .messages: return .messages
            case .shortVideos, .socialFeeds, .games, .other: return nil
            }
        }
    }

    /// Sorts (and implicitly de-duplicates against the canonical list) by priority.
    private static func canonical<S: Sequence>(_ apps: S) -> [DistractionApp]
    where S.Element == DistractionApp {
        let set = Set(apps)
        return DistractionApp.allCases.filter(set.contains)
    }
}

/// Method-aware presentation copy for the narrow cycle tile in the diagnosis.
/// The visual value stays compact enough for one line while VoiceOver retains the
/// complete regimen or routine detail that the tile previously displayed.
struct ProtectionPlanCycleStatContent: Equatable {
    let icon: PillieIcon.Glyph
    let compactValue: String
    let accessibilityValue: String
    let label: String

    static func make(
        method: ContraceptiveMethod,
        regimen: PillPack.PillRegimenPreset,
        activeDays: Int,
        breakDays: Int,
        locale: Locale = PillieLocalization.appLocale
    ) -> ProtectionPlanCycleStatContent {
        let label = PillieLocalization.string(
            "onboarding.plan.current_cycle",
            locale: locale
        )

        switch method {
        case .pill:
            return ProtectionPlanCycleStatContent(
                icon: method.icon,
                compactValue: "\(activeDays)/\(breakDays)",
                accessibilityValue: regimen.localizedScheduleSummary(locale: locale),
                label: label
            )
        case .patch:
            return ProtectionPlanCycleStatContent(
                icon: method.icon,
                compactValue: method.localizedTitle(locale: locale),
                accessibilityValue: method.localizedRoutineDescriptor(locale: locale),
                label: label
            )
        case .ring:
            return ProtectionPlanCycleStatContent(
                icon: method.icon,
                compactValue: method.localizedTitle(locale: locale),
                accessibilityValue: method.localizedRoutineDescriptor(locale: locale),
                label: label
            )
        }
    }
}
