//
//  PillieShieldConfigurationExtension.swift
//  PillieShieldConfiguration
//
//  Provides branded shield UI when blocked apps are opened.
//  Uses Pillie design tokens for consistent branding.
//

import ManagedSettingsUI
import ManagedSettings
import UIKit

final class PillieShieldConfigurationExtension: ShieldConfigurationDataSource {
    private enum Palette {
        static let glassTint = UIColor(red: 41/255, green: 37/255, blue: 36/255, alpha: 0.35) // #292524
        static let title = UIColor(red: 253/255, green: 252/255, blue: 248/255, alpha: 1) // #FDFCF8
        static let subtitle = UIColor(red: 253/255, green: 252/255, blue: 248/255, alpha: 0.78) // #FDFCF8
        static let buttonBackground = UIColor.white
        static let buttonLabel = UIColor.black
    }

    private let defaults = AppGroupConstants.sharedDefaults

    private var blockingReason: String {
        defaults?.string(forKey: AppGroupKeys.blockingReason)
            ?? localized("shield.blocking_reason")
    }

    private nonisolated func localized(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: nil, table: "Shield")
    }

    override nonisolated func configuration(shielding application: Application) -> ShieldConfiguration {
        makeShieldConfiguration(blocked: application.localizedDisplayName)
    }

    override nonisolated func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        makeShieldConfiguration(blocked: application.localizedDisplayName)
    }

    override nonisolated func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        makeShieldConfiguration(blocked: webDomain.domain)
    }

    override nonisolated func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        makeShieldConfiguration(blocked: webDomain.domain)
    }

    /// "Instagram will be waiting." when the system gives a name, else "This app will be waiting."
    private nonisolated func waitingLine(blocked name: String?) -> String {
        guard let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
            return localized("shield.secondary")
        }
        return String(format: localized("shield.secondary.named"), name)
    }

    private nonisolated func makeShieldConfiguration(blocked name: String?) -> ShieldConfiguration {
        // Rendering the shield IS the intercept — the aha moment behind
        // blocker_intervention_fired (#161). This extension has no network,
        // so the count accumulates in the App Group and the main app flushes
        // it to PostHog on next open. Coarse count only; the shielded app is
        // never recorded.
        BlockerInterventionSharedState().recordIntercept()

        let reason = blockingReason.trimmingCharacters(in: .whitespacesAndNewlines)
        let first = reason.isEmpty ? localized("shield.subtitle") : reason
        let subtitleText = "\n\(first)\n\n\(waitingLine(blocked: name))"

        return ShieldConfiguration(
            // The tint must stay translucent, since an opaque background color
            // hides the blur. The colors are fixed because the system renders
            // the shield outside our process, so dynamic light/dark colors
            // cannot be trusted.
            backgroundBlurStyle: .systemThinMaterialDark,
            backgroundColor: Palette.glassTint,
            icon: UIImage(named: "ShieldIcon"),
            title: ShieldConfiguration.Label(
                text: "\(localized("shield.title")) ✨",
                color: Palette.title
            ),
            subtitle: ShieldConfiguration.Label(
                text: subtitleText,
                color: Palette.subtitle
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: localized("shield.primary_action"),
                color: Palette.buttonLabel
            ),
            primaryButtonBackgroundColor: Palette.buttonBackground
        )
    }
}
