//
//  ReminderSoundAddFlowLayer.swift
//  Pillie
//

import os
import SwiftUI

/// "Add your own sound" laid over the picker. Two surfaces, each a card that
/// grows into a screen (MOTION.md): the coral card grows into the coral Add
/// screen, and a tapped tile grows into the white Record or Pick the best
/// part screen. Save shrinks the white screen into the new row in Your sounds.
/// With Reduce Motion each screen fades in and out where it is.
struct ReminderSoundAddFlowLayer: View {
    @Binding var flow: ReminderSoundAddFlow?
    let store: PillStore
    let player: ReminderSoundPreviewPlayer
    /// The picker's coral card, in the sheet's coordinate space.
    let addCardFrame: CGRect?
    /// Your sounds rows, in the sheet's coordinate space.
    let rowFrames: [UUID: CGRect]
    /// Whether the flow opened straight on a draft (a shared file, or the debug link).
    let opensOnDraft: Bool
    /// The white screen has landed on the new row: its check can pop.
    let onLanded: (UUID) -> Void

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.locale) private var locale

    @State private var motion = Motion()
    @State private var tileFrames: [ReminderSoundAddTile: CGRect] = [:]

    private let settingsFeedback = SettingsInteractionFeedback()
    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    /// Where each surface stands. Each flag animates on its own curve.
    private struct Motion: Equatable {
        var addGrown = false
        var addShown = false
        /// The coral screen is drawn at all; Save drops it at once.
        var addPresent = true
        var detailGrown = false
        var detailShown = false
        /// Reduce Motion, and the last moment after landing: the white screen's opacity.
        var detailVisible = true
        var addVisible = true
        /// The new sound the white screen shrinks into.
        var landing: UUID?
    }

    private var step: ReminderSoundAddFlow.Step { flow?.step ?? .sources }
    private var hasDetail: Bool { step != .sources }

    var body: some View {
        ZStack {
            if motion.addPresent {
                GrowingSurface(
                    origin: addCardFrame,
                    originRadius: 24,
                    progress: motion.addGrown ? 1 : 0,
                    fill: PillieTheme.coral
                ) {
                    ReminderSoundAddScreen(
                        shown: motion.addShown,
                        onBack: closeAdd,
                        onRecord: { openDetail(.record, from: .record) },
                        onDraft: { draft, tile in openDetail(.trim(draft), from: tile) },
                        onTileFrame: { tile, frame in tileFrames[tile] = frame }
                    )
                }
                .opacity(motion.addVisible ? 1 : 0)
                .accessibilityHidden(hasDetail)
            }
            if hasDetail {
                GrowingSurface(
                    origin: detailOrigin,
                    originRadius: motion.landing == nil ? 28 : 24,
                    progress: motion.detailGrown ? 1 : 0,
                    fill: PillieTheme.cardWhite
                ) {
                    detailContent
                }
                .opacity(motion.detailVisible ? 1 : 0)
                .onAppear(perform: growDetail)
            }
        }
        .onAppear(perform: growAdd)
    }

    @ViewBuilder
    private var detailContent: some View {
        switch step {
        case .sources:
            EmptyView()
        case .record:
            ReminderSoundRecordScreen(
                shown: motion.detailShown,
                onBack: closeDetail,
                onRecorded: { draft in
                    withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion)) {
                        flow?.step = .trim(draft)
                    }
                }
            )
            .transition(.opacity)
        case .trim(let draft):
            ReminderSoundTrimScreen(
                initial: draft,
                shown: motion.detailShown,
                player: player,
                onBack: closeDetail,
                onSave: save
            )
            .transition(.opacity)
        }
    }

    /// The tile it grew from, or the new row it lands on. Nil: it fades.
    private var detailOrigin: CGRect? {
        if let landing = motion.landing {
            return rowFrames[landing]
        }
        return flow?.origin.flatMap { tileFrames[$0] }
    }

    private var isCalm: Bool { accessibilityReduceMotion || PerformanceTier.current == .constrained }

    // MARK: - The coral screen

    private func growAdd() {
        if opensOnDraft {
            motion.addGrown = true
            motion.addShown = true
            return
        }
        if isCalm || addCardFrame == nil {
            motion.addGrown = true
            motion.addVisible = false
            motion.addShown = true
            withAnimation(PillieMotion.animation(for: .surfaceOpen, accessibilityReduceMotion: true)) {
                motion.addVisible = true
            }
            return
        }
        // The next turn of the run loop: the screen is built by then, so the first frame of
        // the movement only draws (MOTION.md rule 7).
        DispatchQueue.main.async {
            withAnimation(PillieMotion.animation(for: .surfaceOpen)) { motion.addGrown = true }
            motion.addShown = true
        }
    }

    private func closeAdd() {
        settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
        if isCalm || addCardFrame == nil {
            withAnimation(PillieMotion.animation(for: .surfaceClose, accessibilityReduceMotion: true)) {
                motion.addVisible = false
            } completion: {
                flow = nil
            }
            return
        }
        motion.addShown = false
        withAnimation(PillieMotion.animation(for: .surfaceClose).delay(GrowingSurfaceMotion.contentOutDuration)) {
            motion.addGrown = false
        } completion: {
            flow = nil
        }
    }

    // MARK: - The white screen

    private func openDetail(_ step: ReminderSoundAddFlow.Step, from tile: ReminderSoundAddTile) {
        settingsFeedback.openRow(accessibilityReduceMotion: accessibilityReduceMotion)
        player.stop()
        motion.detailGrown = false
        motion.detailShown = false
        motion.detailVisible = true
        flow?.origin = tile
        flow?.step = step
    }

    /// Runs when the white surface is inserted at its tile's frame.
    private func growDetail() {
        if isCalm || detailOrigin == nil {
            motion.detailGrown = true
            motion.detailVisible = false
            motion.detailShown = true
            withAnimation(PillieMotion.animation(for: .surfaceOpen, accessibilityReduceMotion: true)) {
                motion.detailVisible = true
            }
            return
        }
        DispatchQueue.main.async {
            withAnimation(PillieMotion.animation(for: .surfaceOpen)) { motion.detailGrown = true }
            motion.detailShown = true
        }
    }

    private func closeDetail() {
        settingsFeedback.chooseOption(accessibilityReduceMotion: accessibilityReduceMotion)
        if case .trim(let draft) = step {
            SoundImport.discard(draft)
        }
        if isCalm || detailOrigin == nil {
            withAnimation(PillieMotion.animation(for: .surfaceClose, accessibilityReduceMotion: true)) {
                motion.detailVisible = false
            } completion: {
                leaveDetail()
            }
            return
        }
        motion.detailShown = false
        withAnimation(PillieMotion.animation(for: .surfaceClose).delay(GrowingSurfaceMotion.contentOutDuration)) {
            motion.detailGrown = false
        } completion: {
            leaveDetail()
        }
    }

    private func leaveDetail() {
        flow?.step = .sources
        flow?.origin = nil
        motion.detailGrown = false
        motion.detailShown = false
        motion.detailVisible = true
    }

    // MARK: - Save

    /// Keeps the file, picks it on the tab the person came from, and shrinks
    /// the white screen into its new row.
    private func save(_ draft: SoundDraft, _ rendered: RenderedSound) throws {
        guard let flow else { return }
        let name = CustomSound.resolvedName(
            draft.name,
            fallback: PillieLocalization.string(draft.source.defaultNameKey, locale: locale)
        )
        let sound = try CustomSoundLibrary.shared.add(
            renderedFile: rendered.url,
            name: name,
            duration: rendered.duration,
            source: draft.source
        )
        SoundImport.discard(draft)
        settingsFeedback.commitScheduleSave(accessibilityReduceMotion: accessibilityReduceMotion)
        ScheduleCriticalSettingChange.saveSettingsReminderSound(
            store: store,
            settings: store.reminderSound.selecting(.custom(sound.id), on: flow.tab)
        )
        land(on: sound.id)
    }

    private func land(on id: UUID) {
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            motion.addPresent = false
            motion.landing = id
        }
        if isCalm {
            withAnimation(PillieMotion.animation(for: .surfaceClose, accessibilityReduceMotion: true)) {
                motion.detailVisible = false
            } completion: {
                onLanded(id)
                flow = nil
            }
            return
        }
        motion.detailShown = false
        withAnimation(PillieMotion.animation(for: .surfaceClose).delay(GrowingSurfaceMotion.contentOutDuration)) {
            motion.detailGrown = false
        } completion: {
            onLanded(id)
            withAnimation(GrowingSurfaceMotion.landedFade) {
                motion.detailVisible = false
            } completion: {
                flow = nil
            }
        }
    }
}
