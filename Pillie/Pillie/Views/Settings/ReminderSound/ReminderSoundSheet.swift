//
//  ReminderSoundSheet.swift
//  Pillie
//

import os
import SwiftUI
import UIKit
import UserNotifications

/// Settings > Reminder sound (Pillie+), a sheet (Paper, "Reminder sound ·
/// picker", boards 2, 8 and 9). Two tabs: the first reminder's sound, with
/// Shuffle, and the follow-ups' sound. Every tap saves and reschedules; tapping
/// a row also plays it. "Send me a test" floats at the bottom. The coral
/// card at the top opens "Add your own sound" over the list, and the sounds
/// the person made sit in Your sounds.
struct ReminderSoundSheet: View {
    let store: PillStore

    /// Frames the add flow grows from and lands on are measured in this space.
    static let coordinateSpace = "reminderSoundSheet"

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    @State private var tab: ReminderSoundTab = .first
    @State private var player = ReminderSoundPreviewPlayer()
    @State private var testSentAt: Date?
    @State private var addFlow: ReminderSoundAddFlow?
    @State private var opensOnDraft = false
    @State private var addCardFrame: CGRect?
    @State private var rowFrames: [UUID: CGRect] = [:]
    @State private var renaming: CustomSound?
    @State private var renameText = ""
    @State private var deleting: CustomSound?
    /// The sound Save just landed on; its check pops once.
    @State private var landedSound: UUID?
    /// A sound file someone sent, while it is read or if it failed.
    @State private var incoming: ReminderSoundIncoming?

    @Namespace private var tabThumb

    private let settingsFeedback = SettingsInteractionFeedback()

    private var settings: ReminderSoundSettings { store.reminderSound }
    private var library: CustomSoundLibrary { .shared }

    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    var body: some View {
        ZStack {
            picker
                .accessibilityHidden(addFlow != nil || incoming != nil)
            if addFlow != nil {
                ReminderSoundAddFlowLayer(
                    flow: $addFlow,
                    store: store,
                    player: player,
                    addCardFrame: addCardFrame,
                    rowFrames: rowFrames,
                    opensOnDraft: opensOnDraft,
                    onLanded: { landedSound = $0 }
                )
            }
            if let incoming {
                ReminderSoundIncomingScreen(state: incoming) {
                    withAnimation(quickFade) { self.incoming = nil }
                }
                .transition(.opacity)
            }
        }
        .coordinateSpace(.named(Self.coordinateSpace))
        .interactiveDismissDisabled(isAddingWork || incoming == .preparing)
        .task {
            player.warmUp()
            await openPendingDraft()
        }
        .onReceive(NotificationCenter.default.publisher(for: .pillieIncomingSoundFile)) { _ in
            guard let url = IncomingSoundFile.takeFile() else { return }
            Task { await openIncoming(url) }
        }
        .onChange(of: addFlow == nil) { _, closed in
            if closed { opensOnDraft = false }
        }
        .alert(
            string("reminder_sound.custom.rename.title"),
            isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }),
            presenting: renaming
        ) { sound in
            TextField(sound.name, text: $renameText)
                .accessibilityIdentifier("reminderSoundRenameField")
            Button(string("global.action.cancel"), role: .cancel) {}
            Button(string("global.action.save")) { rename(sound) }
        }
        .confirmationDialog(
            deleting.map { PillieLocalization.formatted("reminder_sound.custom.delete.title", locale: locale, arguments: $0.name) } ?? "",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible,
            presenting: deleting
        ) { sound in
            Button(string("reminder_sound.custom.delete"), role: .destructive) { delete(sound) }
            Button(string("global.action.cancel"), role: .cancel) {}
        } message: { _ in
            Text(string("reminder_sound.custom.delete.message"))
        }
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            tabs
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    addCard
                    switch tab {
                    case .first:
                        shuffleCard
                    case .followUps:
                        sameAsFirstCard
                    }
                    card { row(.system) }
                    if !library.sounds.isEmpty {
                        yourSounds
                    }
                    ForEach(PresetSoundGroup.allCases, id: \.self) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            SettingsSectionHeader(title: string(group.titleKey))
                                .padding(.top, 8)
                            card {
                                ForEach(Array(group.sounds.enumerated()), id: \.element) { index, sound in
                                    if index > 0 {
                                        ReminderSoundDivider()
                                    }
                                    row(.preset(sound))
                                }
                            }
                        }
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom, spacing: 0) { testBar }
        }
        .padding(.horizontal, PillieTheme.screenHorizontalPadding)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PillieTheme.bg.ignoresSafeArea())
        .task(id: scenePhase) {
            await NotificationPermission.shared.refresh()
        }
        .task(id: testSentAt) {
            guard testSentAt != nil else { return }
            guard (try? await Task.sleep(for: .seconds(ReminderSoundTest.delay))) != nil else { return }
            testSentAt = nil
        }
        .onDisappear { player.close() }
    }

    // MARK: - Header and tabs

    private var header: some View {
        VStack(spacing: 12) {
            Capsule()
                .fill(PillieTheme.hairline)
                .frame(width: 36, height: 5)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            HStack(spacing: 12) {
                Text(string("settings.reminder_sound.title"))
                    .font(.pillieExtraBold(28))
                    .pillieTracking(-0.56)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                SettingsGlassButton(kind: .close) { dismiss() }
            }
            .padding(.horizontal, 4)
            .padding(.top, 8)
        }
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(ReminderSoundTab.allCases, id: \.self) { option in
                let isSelected = tab == option
                Button {
                    guard !isSelected else { return }
                    settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
                    player.stop()
                    withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
                        tab = option
                    }
                } label: {
                    Text(string(option.titleKey))
                        .font(.pillie(16, weight: isSelected ? .bold : .medium))
                        .foregroundStyle(isSelected ? PillieTheme.textPrimary : PillieTheme.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(PillieTheme.cardWhite)
                                    .shadow(color: ReminderSoundColor.tabShadow, radius: 1.5, y: 1)
                                    // Reduce Motion: a thumb per tab, so it fades instead of sliding.
                                    .matchedGeometryEffect(
                                        id: accessibilityReduceMotion ? "thumb.\(option.identifierSuffix)" : "thumb",
                                        in: tabThumb
                                    )
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("reminderSoundTab\(option.identifierSuffix)")
            }
        }
        .padding(4)
        .background(ReminderSoundColor.tabTrack, in: Capsule())
    }

    // MARK: - Cards

    private var shuffleCard: some View {
        card {
            Toggle(isOn: Binding(
                get: { settings.isShuffling },
                set: { isOn in
                    player.stop()
                    save(settings.shuffling(isOn))
                }
            )) {
                HStack(spacing: 12) {
                    PillieIcon(.swap, tone: .ink, size: 22)
                        .frame(width: 32, height: 32)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(string("reminder_sound.shuffle.title"))
                            .font(.pillie(17, weight: .semibold))
                            .foregroundStyle(PillieTheme.textPrimary)
                        Text(shuffleDetail)
                            .font(.pillie(14))
                            .foregroundStyle(PillieTheme.textMuted)
                            .contentTransition(.opacity)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(PillieSwitchStyle())
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .accessibilityIdentifier("reminderSoundShuffle")
        }
    }

    private var shuffleDetail: String {
        guard settings.isShuffling else { return string("reminder_sound.shuffle.detail") }
        return PillieLocalization.formatted("reminder_sound.shuffle.in_mix", locale: locale, arguments: Int64(settings.mix.count))
    }

    private var sameAsFirstCard: some View {
        let isSelected = settings.followUp == .sameAsFirst
        let todaysFirst = settings.choice(for: .first, dueDayEpoch: todayEpoch)
        return card {
            ReminderSoundRow(
                title: string("reminder_sound.same_as_first"),
                detail: ReminderSoundNames.firstReminder(settings, locale: locale),
                preview: previewControl(for: todaysFirst, named: ReminderSoundNames.name(todaysFirst, locale: locale)),
                mark: .single(isSelected: isSelected),
                identifier: .sound("same_as_first")
            ) {
                settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
                save(settings.followingFirst())
                player.play(todaysFirst)
            }
        }
    }

    private func row(
        _ choice: ReminderSoundChoice,
        detail: String? = nil,
        identifier: ReminderSoundRow.Identifier? = nil,
        popsMark: Bool = false
    ) -> some View {
        let name = ReminderSoundNames.name(choice, locale: locale)
        let isSelected = settings.isSelected(choice, on: tab)
        let multiSelect = tab == .first && settings.isShuffling
        return ReminderSoundRow(
            title: name,
            detail: detail,
            preview: previewControl(for: choice, named: name),
            mark: multiSelect ? .multiple(isSelected: isSelected) : .single(isSelected: isSelected),
            identifier: identifier ?? .sound(ReminderSoundNames.identifierSuffix(choice)),
            popsMark: popsMark
        ) {
            settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
            save(settings.selecting(choice, on: tab))
            player.play(choice)
        }
    }

    private func previewControl(for choice: ReminderSoundChoice, named name: String) -> ReminderSoundRow.Preview {
        guard ReminderSoundFile.previewURL(for: choice) != nil else { return .unavailable }
        let isPlaying = player.playing == choice
        return .button(
            isPlaying: isPlaying,
            label: PillieLocalization.formatted(
                isPlaying ? "reminder_sound.stop" : "reminder_sound.play",
                locale: locale,
                arguments: name
            ),
            action: { player.toggle(choice) }
        )
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(PillieTheme.cardWhite)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: ReminderSoundColor.cardShadow, radius: 1, y: 1)
    }

    // MARK: - Your own sounds

    /// Paper, board 2: the coral card that grows into "Add your own sound".
    private var addCard: some View {
        Button(action: openAdd) {
            HStack(spacing: 14) {
                PillieIcon(.plus, tone: .white, size: 16)
                    .frame(width: 40, height: 40)
                    .background(PillieTheme.textPrimary, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(string("reminder_sound.add.card.title"))
                        .font(.pillie(18, weight: .bold))
                        .foregroundStyle(PillieTheme.textPrimary)
                    Text(string("reminder_sound.add.card.detail"))
                        .font(.pillie(14))
                        .foregroundStyle(PillieTheme.textPrimary.opacity(0.72))
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            // Faded while open: the coral surface stands in for it.
            .opacity(addFlow == nil ? 1 : 0)
            .animation(GrowingSurfaceMotion.contentOut, value: addFlow == nil)
            .background(PillieTheme.coral, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(SettingsPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("reminderSoundAddCard")
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .named(Self.coordinateSpace))
        } action: { frame in
            addCardFrame = frame
        }
    }

    /// Paper, board 7: the person's sounds, newest first, above Calm.
    private var yourSounds: some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingsSectionHeader(title: string("reminder_sound.custom.group"))
                .padding(.top, 8)
            card {
                ForEach(Array(library.sounds.enumerated()), id: \.element.id) { index, sound in
                    if index > 0 {
                        ReminderSoundDivider()
                    }
                    row(
                        .custom(sound.id),
                        detail: ReminderSoundNames.detail(sound, locale: locale),
                        identifier: .custom(index),
                        popsMark: landedSound == sound.id
                    )
                    .onGeometryChange(for: CGRect.self) {
                        $0.frame(in: .named(Self.coordinateSpace))
                    } action: { frame in
                        rowFrames[sound.id] = frame
                    }
                    .contextMenu {
                        Button(string("reminder_sound.custom.rename")) { startRename(sound) }
                        Button(string("reminder_sound.custom.delete"), role: .destructive) { deleting = sound }
                    }
                    .accessibilityAction(named: string("reminder_sound.custom.rename")) { startRename(sound) }
                    .accessibilityAction(named: string("reminder_sound.custom.delete")) { deleting = sound }
                }
            }
        }
    }

    private func openAdd() {
        settingsFeedback.openRow(accessibilityReduceMotion: accessibilityReduceMotion)
        player.stop()
        opensOnDraft = false
        addFlow = ReminderSoundAddFlow(tab: tab)
    }

    /// Recording or trimming: a stray swipe must not throw the take away.
    private var quickFade: Animation {
        PillieMotion.animation(for: .quick, accessibilityReduceMotion: accessibilityReduceMotion)
    }

    /// A file someone sent replaces whatever the person was adding, and opens
    /// on Pick the best part. Nothing is kept until Save.
    private func openIncoming(_ url: URL) async {
        if case .trim(let draft)? = addFlow?.step {
            SoundImport.discard(draft)
        }
        player.stop()
        addFlow = nil
        withAnimation(quickFade) { incoming = .preparing }
        do {
            let draft = try await IncomingSoundFile.prepare(url)
            opensOnDraft = true
            addFlow = ReminderSoundAddFlow(tab: tab, step: .trim(draft))
            withAnimation(quickFade) { incoming = nil }
        } catch let error as SoundImportError {
            withAnimation(quickFade) { incoming = .failed(error) }
        } catch {
            Self.logger.error("Pillie stopped reading a sent sound: \(error.localizedDescription, privacy: .public)")
            incoming = nil
        }
    }

    private var isAddingWork: Bool {
        guard let addFlow else { return false }
        return addFlow.step != .sources
    }

    private func startRename(_ sound: CustomSound) {
        renameText = sound.name
        renaming = sound
    }

    private func rename(_ sound: CustomSound) {
        do {
            try library.rename(sound.id, to: renameText)
        } catch {
            Self.logger.error("Pillie custom sound rename failed \(sound.id.uuidString, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Settings let go of the sound first, so no reminder is left pointing at a file that is gone.
    private func delete(_ sound: CustomSound) {
        settingsFeedback.sensitiveOrDestructiveChange(accessibilityReduceMotion: accessibilityReduceMotion)
        if player.playing == .custom(sound.id) {
            player.stop()
        }
        save(settings.removing(.custom(sound.id)))
        do {
            try withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
                try library.delete(sound.id)
            }
            rowFrames[sound.id] = nil
        } catch {
            Self.logger.error("Pillie custom sound delete failed \(sound.id.uuidString, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Starts each visit with an empty drafts folder, then opens a draft the
    /// debug link asked for.
    private func openPendingDraft() async {
        guard addFlow == nil else { return }
        SoundImport.clearWorkingDirectory()
        if let url = IncomingSoundFile.takeFile() {
            await openIncoming(url)
            return
        }
        #if DEBUG
        guard let preset = ReminderSoundDebugDraft.take(),
              let url = Bundle.main.url(forResource: preset.rawValue, withExtension: "caf")
        else { return }
        do {
            let draft = try await SoundImport.prepare(url, source: .file)
            opensOnDraft = true
            addFlow = ReminderSoundAddFlow(tab: tab, step: .trim(draft))
        } catch {
            Self.logger.error("Pillie debug sound draft failed: \(error.localizedDescription, privacy: .public)")
        }
        #endif
    }

    // MARK: - Send me a test

    private var testBar: some View {
        let permitted = NotificationPermission.shared.status.permitsNotificationScheduling
        let isWaiting = testSentAt != nil
        let title = !permitted
            ? string("reminder_sound.test.turn_on")
            : string(isWaiting ? "reminder_sound.test.waiting" : "reminder_sound.test.send")
        return Button {
            if permitted {
                sendTest()
            } else {
                turnOnNotifications()
            }
        } label: {
            HStack(spacing: 8) {
                PillieIcon(.bell, tone: .ink, size: 18)
                Text(title)
                    .font(.pillie(16, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(.opacity)
            }
            .padding(.horizontal, 22)
            .frame(minHeight: 48)
            .background(PillieTheme.cardWhite, in: Capsule())
            .shadow(color: ReminderSoundColor.pillShadow, radius: 5, y: 2)
            .opacity(isWaiting ? 0.6 : 1)
            .contentShape(Capsule())
        }
        .buttonStyle(SettingsPressStyle())
        .disabled(isWaiting)
        .accessibilityIdentifier("reminderSoundTest")
        .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: accessibilityReduceMotion), value: title)
        .frame(maxWidth: .infinity)
        .padding(.top, 28)
        .padding(.bottom, 8)
        .background {
            LinearGradient(
                stops: [
                    .init(color: PillieTheme.bg.opacity(0), location: 0),
                    .init(color: PillieTheme.bg, location: 0.42),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    private func sendTest() {
        // A preview still playing would cover the test's own sound.
        player.stop()
        settingsFeedback.commitScheduleSave(accessibilityReduceMotion: accessibilityReduceMotion)
        let slot = tab.slot
        let copy = ReminderSoundTest.copy(for: slot, store: store, isPlus: SubscriptionManager.shared.hasPlusAccess)
        NotificationManager.shared.sendReminderSoundTest(
            title: copy.title,
            body: copy.body,
            soundName: ReminderSoundFile.name(for: settings.choice(for: slot, dueDayEpoch: todayEpoch)),
            delay: ReminderSoundTest.delay
        )
        testSentAt = Date()
    }

    /// The same two paths the app uses elsewhere: iOS's prompt when it was
    /// never asked, Pillie's page in the Settings app after a refusal.
    private func turnOnNotifications() {
        settingsFeedback.openRow(accessibilityReduceMotion: accessibilityReduceMotion)
        guard NotificationPermission.shared.status == .notDetermined else {
            guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
            openURL(url)
            return
        }
        NotificationManager.shared.requestAuthorization { granted in
            guard granted else { return }
            NotificationManager.shared.requestReschedule(from: store, reason: "reminder-sound-permission")
        }
    }

    // MARK: - Values

    private var todayEpoch: Int {
        Int(Calendar.current.startOfDay(for: store.today).timeIntervalSince1970)
    }

    private func save(_ next: ReminderSoundSettings) {
        ScheduleCriticalSettingChange.saveSettingsReminderSound(store: store, settings: next)
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}

/// One sound: its play button, its name, and the check or checkbox.
private struct ReminderSoundRow: View {
    enum Preview {
        /// The iPhone's sound has no file to play.
        case unavailable
        case button(isPlaying: Bool, label: String, action: () -> Void)
    }

    enum Mark {
        /// A round check on the one picked sound.
        case single(isSelected: Bool)
        /// A square checkbox per sound in the shuffle mix.
        case multiple(isSelected: Bool)

        var isSelected: Bool {
            switch self {
            case .single(let isSelected), .multiple(let isSelected): isSelected
            }
        }
    }

    /// What ends up in the accessibility identifier.
    enum Identifier {
        /// `reminderSound_<suffix>`.
        case sound(String)
        /// `reminderSoundCustom_<index>`, an own sound by its place in Your sounds.
        case custom(Int)
    }

    let title: String
    let detail: String?
    let preview: Preview
    let mark: Mark
    let identifier: Identifier
    var popsMark = false
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            previewSlot
            switch identifier {
            case .sound(let suffix):
                choiceButton.accessibilityIdentifier("reminderSound_\(suffix)")
            case .custom(let index):
                choiceButton.accessibilityIdentifier("reminderSoundCustom_\(index)")
            }
        }
        .padding(.horizontal, 16)
    }

    private var choiceButton: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.pillie(17, weight: mark.isSelected ? .semibold : .medium))
                        .foregroundStyle(PillieTheme.textPrimary)
                    if let detail {
                        Text(detail)
                            .font(.pillie(13))
                            .foregroundStyle(PillieTheme.textMuted)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                markView
                    .modifier(ReminderSoundPop(trigger: popsMark, isActive: popsMark, from: 0.4, spring: .rewardSpring))
            }
            .frame(minHeight: detail == nil ? 54 : 62)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(detail.map { "\(title), \($0)" } ?? title)
        .accessibilityAddTraits(mark.isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private var previewSlot: some View {
        switch preview {
        case .unavailable:
            PillieIcon(.bell, tone: .ink, size: 16)
                .frame(width: 32, height: 32)
                .background(PillieTheme.coralLight, in: Circle())
                .accessibilityHidden(true)
        case .button(let isPlaying, let label, let action):
            Button(action: action) {
                Group {
                    if isPlaying {
                        HStack(spacing: 2.5) {
                            ForEach([8, 14, 10], id: \.self) { height in
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(PillieTheme.coral)
                                    .frame(width: 3, height: CGFloat(height))
                            }
                        }
                        .frame(width: 32, height: 32)
                        .background(PillieTheme.textPrimary, in: Circle())
                    } else {
                        PillieIcon(.play, tone: .ink, size: 14)
                            .frame(width: 32, height: 32)
                            .background(PillieTheme.coralLight, in: Circle())
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
            }
            .buttonStyle(SettingsPressStyle())
            .padding(.horizontal, -6)
            .accessibilityLabel(label)
        }
    }

    @ViewBuilder
    private var markView: some View {
        switch mark {
        case .single(let isSelected):
            ZStack {
                if isSelected {
                    Circle().fill(PillieTheme.verifiedGreen)
                    checkmark
                }
            }
            .frame(width: 24, height: 24)
        case .multiple(let isSelected):
            ZStack {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(PillieTheme.verifiedGreen)
                    checkmark
                } else {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(ReminderSoundColor.checkboxBorder, lineWidth: 2)
                }
            }
            .frame(width: 24, height: 24)
        }
    }

    private var checkmark: some View {
        PillieIcon(.check, tone: .white, size: 14)
            .accessibilityHidden(true)
    }
}

private struct ReminderSoundDivider: View {
    var body: some View {
        Rectangle()
            .fill(ReminderSoundColor.divider)
            .frame(height: 1)
    }
}

private enum ReminderSoundColor {
    static let tabTrack = Color(hex: "EFECE6")
    static let tabShadow = Color(hex: "292524").opacity(0.12)
    static let cardShadow = Color(hex: "292524").opacity(0.05)
    static let pillShadow = Color(hex: "292524").opacity(0.1)
    static let divider = Color(hex: "F3F1EC")
    static let checkboxBorder = Color(hex: "DAD7D1")
}

/// "Send me a test": the words a real reminder in that slot would carry today.
enum ReminderSoundTest {
    /// The app shows a reminder with its sound in the foreground, so a short wait is enough.
    /// The trigger needs an interval above zero.
    static let delay: TimeInterval = 1

    static func copy(
        for slot: ReminderSoundSlot,
        store: PillStore,
        isPlus: Bool
    ) -> (title: String, body: String) {
        let action = store.dueAction(on: store.today)
            ?? DoseScheduleEngine.nextDueActions(from: store.today, limit: 1, pack: store.pack).first
        switch (slot, action) {
        case (.first, let action?):
            return (
                CustomReminderCopy.effective(
                    custom: store.customDueReminderTitle,
                    default: action.reminderTitle,
                    cap: CustomReminderCopy.titleCap,
                    isPlus: isPlus
                ),
                CustomReminderCopy.effective(
                    custom: store.customDueReminderBody,
                    default: action.reminderBody,
                    cap: CustomReminderCopy.bodyCap,
                    isPlus: isPlus
                )
            )
        case (.first, nil), (.followUp, _):
            return (
                CustomReminderCopy.effective(
                    custom: store.customRetryReminderTitle,
                    default: NotificationManager.defaultRetryTitle,
                    cap: CustomReminderCopy.titleCap,
                    isPlus: isPlus
                ),
                CustomReminderCopy.effective(
                    custom: store.customRetryReminderBody,
                    default: NotificationManager.defaultRetryBody,
                    cap: CustomReminderCopy.bodyCap,
                    isPlus: isPlus
                )
            )
        }
    }
}
