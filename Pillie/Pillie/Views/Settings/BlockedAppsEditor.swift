//
//  BlockedAppsEditor.swift
//  Pillie
//
//  The App blocking screen (Paper, A2 · App blocking sub-screen · all
//  states, ENG-255). Pushed from Settings; a sheet from the Home card, Plus
//  setup and the update-trial announcement. It asks for Screen Time itself,
//  so no entry point can open it dead, and an install that was never asked
//  reads a lead-in before Apple's alert. There is no Done button: picks save
//  when Apple's picker closes and the switch saves on tap.
//

import SwiftUI
import FamilyControls

struct BlockedAppsEditor: View {
    enum Presentation {
        /// Pushed on the Settings stack with the clear glass back button.
        case push
        /// A sheet with a grabber and the clear glass close button.
        case sheet
    }

    /// The surface that opened the screen, for its Screen Time and save events.
    let surface: AnalyticsBlockerSetupSurface
    var presentation: Presentation = .sheet

    @Environment(\.locale) private var locale
    @Environment(PillStore.self) private var store
    @State private var showPicker = false
    @State private var stage = BlockedAppsAccessStage.opening(
        for: AppBlockingManager.shared.authorizationStatus
    )
    @State private var isRequesting = false
    @State private var blockingWasDone = false

    @Bindable private var blockingManager = AppBlockingManager.shared

    var body: some View {
        frame
            .familyActivityPicker(
                isPresented: $showPicker,
                selection: Bindable(blockingManager).activitySelection
            )
            .onChange(of: showPicker) { wasShown, isShown in
                guard let close = BlockedAppsPickerClose.detect(
                    wasShown: wasShown,
                    isShown: isShown,
                    hasSelection: blockingManager.hasAppsSelected
                ) else { return }
                savePicks(close)
            }
            .onChange(of: blockingManager.blockingEnabled) { _, enabled in
                if enabled {
                    blockingManager.reconcileEnabledBlocking(routine: appBlockingRoutine)
                } else {
                    blockingManager.stopMonitoring()
                }
            }
            .task { await open() }
            // Every surface that sets up blocking opens this screen, so the
            // Plus setup step completes here, not in the strip's sheet.
            .onAppear {
                blockingWasDone = PlusSetupProgress.live(store: store).isDone(.blocking)
            }
            .onDisappear {
                guard !blockingWasDone, PlusSetupProgress.live(store: store).isDone(.blocking) else { return }
                ProductAnalyticsTelemetry.live.plusSetupStep(.blocking, action: .completed)
            }
    }

    @ViewBuilder
    private var frame: some View {
        let title = string("settings.section.blocking")
        switch presentation {
        case .push:
            SettingsSubScreen(title: title) { content }
        case .sheet:
            AppBlockingSheetFrame(title: title) { content }
        }
    }

    private var screenContent: AppBlockingScreenContent {
        .resolve(
            stage: stage,
            hasSelection: blockingManager.hasAppsSelected,
            isEnabled: blockingManager.blockingEnabled
        )
    }

    @ViewBuilder
    private var content: some View {
        switch screenContent {
        case .leadIn:
            AppBlockingAccessCard(
                glyph: .shield,
                title: string("error.screen_time.body"),
                detail: string("settings.blocked_apps.lead_in.next")
            )
            .accessibilityIdentifier("blockedAppsLeadIn")
            Text(string("onboarding.blocking_setup.privacy"))
                .font(.pillie(13, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .padding(.bottom, 6)
            Button(string("global.action.continue")) {
                Task { await requestAccess() }
            }
            .buttonStyle(AppBlockingButtonStyle(height: 56, fontSize: 17))
            .disabled(isRequesting)
            .accessibilityIdentifier("blockedAppsLeadInContinue")
        case .refused:
            AppBlockingAccessCard(
                glyph: .shieldAlert,
                title: string("error.screen_time.title"),
                detail: (blockingManager.refusal ?? .notAllowed).detail(locale: locale)
            )
            .accessibilityIdentifier("blockedAppsScreenTimeRefused")
            Button(string("global.action.retry")) {
                Task { await requestAccess() }
            }
            .buttonStyle(AppBlockingButtonStyle(height: 56, fontSize: 17))
            .disabled(isRequesting)
            .accessibilityIdentifier("blockedAppsTryAgain")
        case .nothingPicked:
            AppBlockingEmptyCard(action: chooseApps)
                .disabled(stage == .requesting)
        case .picks(let isOn):
            let selection = blockingManager.selectionState
            AppBlockingCard(
                selection: selection,
                tiles: PausedAppTile.tiles(for: blockingManager.activitySelection, count: selection.selectedCount),
                reminderTime: SettingsPresentation.time(hour: store.reminderHour, minute: store.reminderMinute, locale: locale),
                isOn: isOn,
                switchValue: $blockingManager.blockingEnabled
            )
            .disabled(stage == .requesting)
            AppBlockingPickRow(count: PausedAppsWording.count(selection, locale: locale), action: chooseApps)
                .disabled(stage == .requesting)
        }
    }

    /// The status can change while the app is away, so the stage is read
    /// again here before anything is asked.
    private func open() async {
        blockingManager.updateAuthorizationStatus()
        stage = .opening(for: blockingManager.authorizationStatus)
        if stage == .leadIn {
            ProductAnalyticsTelemetry.live.editorScreenTimeLeadInViewed(surface: surface)
        }
        if stage.requestsOnOpen {
            await requestAccess()
        }
    }

    private func requestAccess() async {
        guard !isRequesting else { return }
        isRequesting = true
        stage = .resolved(isAuthorized: await blockingManager.ensureAuthorized(from: surface))
        isRequesting = false
    }

    private func chooseApps() {
        guard blockingManager.isAuthorized else { return }
        showPicker = true
    }

    /// What Done used to do, now on the picker closing.
    private func savePicks(_ close: BlockedAppsPickerClose) {
        blockingManager.saveSelectionAndReconcile(routine: appBlockingRoutine)
        ScheduleCriticalSettingChange.blockerSetupChanged(store: store)
        ProductAnalyticsTelemetry.live.blockedAppsSaved(hasSelection: close.hasSelection)
        // #163: the same dedicated event onboarding fires, with this surface,
        // so the day-1 activation metric can tell onboarding setup from later
        // setup.
        if close.countsAsConfigured {
            ProductAnalyticsTelemetry.live.editorBlockerConfigSaved(hasSelection: true, surface: surface)
        }
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }

    private var appBlockingRoutine: AppBlockingManager.RoutineState {
        AppBlockingManager.RoutineState(
            isTodayHandled: store.isTodayHandled,
            liveDay: store.today,
            reminderHour: store.reminderHour,
            reminderMinute: store.reminderMinute,
            method: store.pack.method,
            blockingSchedule: store.blockingScheduleMirror
        )
    }
}

// MARK: - Sheet frame

/// The sheet form (board, "Opened from the Home card or Plus setup"): a drawn
/// grabber, the title with the clear glass close button on the trailing
/// side, and the same content. The sheet is as tall as what it holds.
private struct AppBlockingSheetFrame<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 430

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Capsule()
                    .fill(PillieTheme.hairline)
                    .frame(width: 36, height: 5)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                HStack(spacing: 12) {
                    Text(title)
                        .font(.pillieExtraBold(24))
                        .pillieTracking(-0.24)
                        .foregroundStyle(PillieTheme.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    SettingsGlassButton(kind: .close) { dismiss() }
                }
                .padding(.leading, 4)
                .padding(.top, 6)
                content
            }
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, 28)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(PillieTheme.bg.ignoresSafeArea())
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.hidden)
        .presentationBackground(PillieTheme.bg)
    }
}

// MARK: - Cards

/// The card when apps are picked: dark while blocking is on (and while the
/// apps are paused right now), white with the icons at 45% while it is off.
private struct AppBlockingCard: View {
    let selection: BlockerSelectionState
    let tiles: [PausedAppTile]
    let reminderTime: String
    let isOn: Bool
    let switchValue: Binding<Bool>

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    private static let onBody = Color.white.opacity(0.72)
    private static let darkOverflow = Color(hex: "4B4746")

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                PausedAppsIconRow(
                    tiles: tiles,
                    overflow: max(0, selection.selectedCount - tiles.count),
                    overflowFill: isOn ? Self.darkOverflow : PillieTheme.hairline,
                    overflowInk: isOn ? .white : PillieTheme.textPrimary
                )
                .opacity(isOn ? 1 : 0.45)
                Spacer(minLength: 0)
                Toggle(isOn: switchValue) { EmptyView() }
                    .toggleStyle(PillieSwitchStyle(onTrack: PillieTheme.coral))
                    .fixedSize()
                    .accessibilityLabel(PillieLocalization.string("settings.section.blocking", locale: locale))
                    .accessibilityValue(SettingsPresentation.blockingToggleStatus(isEnabled: isOn, locale: locale))
                    .accessibilityIdentifier("blockedAppsEnabledToggle")
            }
            if isOn {
                words.accessibilityIdentifier("blockedAppsCardOn")
            } else {
                words.accessibilityIdentifier("blockedAppsCardOff")
            }
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isOn ? PillieTheme.dark : PillieTheme.cardWhite, in: cardShape)
        .shadow(color: isOn ? .clear : PillieTheme.cardShadow, radius: PillieTheme.cardShadowRadius, y: PillieTheme.cardShadowY)
        .animation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion), value: isOn)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.pillie(22, weight: .bold))
                .pillieScriptLineSpacing(fontSize: 22)
                .foregroundStyle(isOn ? .white : PillieTheme.textPrimary)
            Text(detail)
                .font(.pillie(15))
                .pillieScriptLineSpacing(fontSize: 15)
                .foregroundStyle(isOn ? Self.onBody : PillieTheme.textMuted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous)
    }

    private var title: String {
        AppBlockingCardWords.title(selection, isOn: isOn, locale: locale)
    }

    private var detail: String {
        AppBlockingCardWords.detail(reminderTime: reminderTime, isOn: isOn, locale: locale)
    }
}

/// Nothing picked: three empty tiles, the Plus setup line and Pick apps in
/// the card. There is nothing to switch yet.
private struct AppBlockingEmptyCard: View {
    let action: () -> Void

    @Environment(\.locale) private var locale

    private static let dashed = Color(hex: "D6D3D1")

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Self.dashed, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        .frame(width: 36, height: 36)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(string("empty.blocked_apps.title"))
                    .font(.pillie(22, weight: .bold))
                    .pillieScriptLineSpacing(fontSize: 22)
                    .foregroundStyle(PillieTheme.textPrimary)
                Text(string("plus_setup.blocking.body"))
                    .font(.pillie(15))
                    .pillieScriptLineSpacing(fontSize: 15)
                    .foregroundStyle(PillieTheme.textMuted)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("blockedAppsNothingPicked")
            Button(string("plus_setup.blocking.action"), action: action)
                .buttonStyle(AppBlockingButtonStyle(height: 52, fontSize: 16))
                .accessibilityIdentifier("blockedAppsPickApps")
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous))
        .shadow(color: PillieTheme.cardShadow, radius: PillieTheme.cardShadowRadius, y: PillieTheme.cardShadowY)
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}

/// "Pick apps" with the count, under the card.
private struct AppBlockingPickRow: View {
    let count: String
    let action: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        title
                        Spacer(minLength: 8)
                        value
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        title
                        value
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                PillieIcon(.chevronRight, tone: .muted, size: 16)
            }
            .padding(.vertical, 16)
            .padding(.leading, 20)
            .padding(.trailing, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: PillieTheme.cardShadow, radius: PillieTheme.cardShadowRadius, y: PillieTheme.cardShadowY)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("blockedAppsPickAppsRow")
    }

    private var title: some View {
        Text(PillieLocalization.string("plus_setup.blocking.action", locale: locale))
            .font(.pillie(16, weight: .bold))
            .foregroundStyle(PillieTheme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var value: some View {
        Text(count)
            .font(.pillie(15, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Screen Time never asked and refused keep today's words, in the board's card.
private struct AppBlockingAccessCard: View {
    let glyph: PillieIcon.Glyph
    let title: String
    let detail: String

    private static let border = Color(hex: "E8EFE8")

    var body: some View {
        VStack(spacing: 12) {
            PillieIcon(glyph, tone: .coral, size: 32)
                .accessibilityHidden(true)
            Text(title)
                .font(.pillie(16, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
            Text(detail)
                .font(.pillie(16))
                .foregroundStyle(PillieTheme.textMuted)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous)
                .strokeBorder(Self.border, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

/// The board's ink capsule: no shadow, sized per place (56 for Continue and
/// Try again, 52 for Pick apps inside the card).
private struct AppBlockingButtonStyle: ButtonStyle {
    let height: CGFloat
    let fontSize: CGFloat

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.pillie(fontSize, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(PillieTheme.dark, in: Capsule())
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed && !accessibilityReduceMotion ? 0.97 : 1)
            .animation(PillieMotion.animation(for: .commitSpring), value: configuration.isPressed)
    }
}

#Preview {
    BlockedAppsEditor(surface: .settings)
}
