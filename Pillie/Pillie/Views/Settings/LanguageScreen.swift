import SwiftUI

/// Settings > Language (Paper, A2 · Settings sub-screens): every language in
/// one white card. A tap switches the app language at once and the screen
/// stays, already in the new language.
struct LanguageScreen: View {
    @Environment(AppLanguagePreference.self) private var languagePreference
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    private let settingsFeedback = SettingsInteractionFeedback()

    var body: some View {
        SettingsSubScreen(title: PillieLocalization.string("settings.language.title", locale: locale)) {
            ScrollViewReader { proxy in
                SettingsCard(cornerRadius: 24) {
                    LazyVStack(spacing: 0) {
                        ForEach(AppLanguage.pickerOrder) { language in
                            if language != .system {
                                SettingsRowDivider()
                            }
                            row(language)
                        }
                    }
                }
                .task {
                    // A language far down the list is the one the person came to change.
                    // After the first layout, by the ForEach id, so a lazy row not drawn
                    // yet is still found.
                    await Task.yield()
                    proxy.scrollTo(languagePreference.selection.id, anchor: .center)
                }
            }

            Text(PillieLocalization.string("settings.language.helper", locale: locale))
                .font(.pillie(14))
                .foregroundStyle(PillieTheme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }

    private func row(_ language: AppLanguage) -> some View {
        let selected = languagePreference.selection == language
        return Button {
            guard !selected else { return }
            settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
            languagePreference.selection = language
        } label: {
            HStack(spacing: 12) {
                Text(rowTitle(for: language))
                    .font(.pillie(16, weight: selected ? .bold : .medium))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                if selected {
                    PillieIcon(.check, tone: .white, size: 14)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .frame(width: 24, height: 24)
                        .background(PillieTheme.textPrimary, in: Circle())
                }
            }
            .padding(.leading, SettingsRowMetrics.leading)
            .padding(.trailing, 16)
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .accessibilityIdentifier("languageRow.\(language.rawValue)")
    }

    private func rowTitle(for language: AppLanguage) -> String {
        if language == .system {
            return PillieLocalization.string("settings.language.system", locale: locale)
        }
        return language.nativeName
    }
}
