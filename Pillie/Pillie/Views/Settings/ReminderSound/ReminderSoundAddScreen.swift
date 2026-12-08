//
//  ReminderSoundAddScreen.swift
//  Pillie
//

import CoreTransferable
import os
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// "Add your own sound" (Paper, "Reminder sound", board 3): the coral screen
/// the picker's card grows into, with a tile per `ReminderSoundAddTile`. Record
/// and Ask a friend open their own screens; Video and Audio file pick
/// something, prepare it here, and hand the draft on.
struct ReminderSoundAddScreen: View {
    /// The content is on screen; false while the surface grows or shrinks.
    let shown: Bool
    let onBack: () -> Void
    /// Record or Ask a friend.
    let onOpen: (ReminderSoundAddTile) -> Void
    let onDraft: (SoundDraft, ReminderSoundAddTile) -> Void
    /// Each tile's frame in the sheet, so the next screen can grow from it.
    let onTileFrame: (ReminderSoundAddTile, CGRect) -> Void

    @Environment(\.locale) private var locale

    @State private var importing: ReminderSoundAddTile?
    @State private var importTask: Task<Void, Never>?
    @State private var importError: SoundImportError?
    @State private var photoItem: PhotosPickerItem?
    @State private var showsFiles = false

    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Capsule()
                .fill(ReminderSoundAddColor.grabber)
                .frame(width: 36, height: 5)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
                .reminderSoundEntrance(shown, order: 0)
            HStack {
                SettingsGlassButton(kind: .back) { back() }
                Spacer(minLength: 0)
            }
            .padding(.top, 8)
            .reminderSoundEntrance(shown, order: 0)
            VStack(alignment: .leading, spacing: 6) {
                Text(string("reminder_sound.add.title"))
                    .font(.pillieExtraBold(34))
                    .pillieTracking(-0.68)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(string("reminder_sound.add.subtitle"))
                    .font(.pillie(16))
                    .foregroundStyle(PillieTheme.textPrimary.opacity(0.72))
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
            .padding(.top, 14)
            .padding(.bottom, 10)
            .reminderSoundEntrance(shown, order: 1)
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(Array(ReminderSoundAddTile.allCases.enumerated()), id: \.element) { index, tile in
                    self.tile(tile)
                        .onGeometryChange(for: CGRect.self) {
                            $0.frame(in: .named(ReminderSoundSheet.coordinateSpace))
                        } action: { frame in
                            onTileFrame(tile, frame)
                        }
                        .reminderSoundEntrance(shown, order: 2 + index / 2)
                }
            }
            if let importError {
                Text(string(importError.messageKey))
                    .font(.pillie(15, weight: .medium))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(ReminderSoundAddColor.message, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .transition(.opacity)
                    .accessibilityIdentifier("reminderSoundImportError")
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, PillieTheme.screenHorizontalPadding)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            photoItem = nil
            runImport(.video, as: .video) {
                guard let movie = try await item.loadTransferable(type: PickedMovie.self) else {
                    throw SoundImportError.unreadable
                }
                return movie.url
            }
        }
        .fileImporter(isPresented: $showsFiles, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url):
                runImport(.file, as: .file) { url }
            case .failure(let error):
                Self.logger.error("Pillie sound file picker failed: \(error.localizedDescription, privacy: .public)")
                importError = .unreadable
            }
        }
        .onDisappear { importTask?.cancel() }
    }

    // MARK: - Tiles

    @ViewBuilder
    private func tile(_ tile: ReminderSoundAddTile) -> some View {
        if importing == tile {
            Button { cancelImport() } label: {
                tileFace(tile, isLoading: true)
            }
            .buttonStyle(SettingsPressStyle())
            .accessibilityIdentifier("reminderSoundSource_\(tile.rawValue)")
        } else {
            switch tile {
            case .record, .friend:
                Button { onOpen(tile) } label: { tileFace(tile, isLoading: false) }
                    .buttonStyle(SettingsPressStyle())
                    .disabled(importing != nil)
                    .accessibilityIdentifier("reminderSoundSource_\(tile.rawValue)")
            case .video:
                PhotosPicker(selection: $photoItem, matching: .videos, photoLibrary: .shared()) {
                    tileFace(tile, isLoading: false)
                }
                .buttonStyle(SettingsPressStyle())
                .disabled(importing != nil)
                .accessibilityIdentifier("reminderSoundSource_\(tile.rawValue)")
            case .file:
                Button { showsFiles = true } label: { tileFace(tile, isLoading: false) }
                    .buttonStyle(SettingsPressStyle())
                    .disabled(importing != nil)
                    .accessibilityIdentifier("reminderSoundSource_\(tile.rawValue)")
            }
        }
    }

    private func tileFace(_ tile: ReminderSoundAddTile, isLoading: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Circle().fill(ReminderSoundAddColor.iconFill(tile))
                if isLoading {
                    ProgressView()
                        .tint(PillieTheme.textPrimary)
                } else {
                    ReminderSoundTileIcon(tile: tile)
                }
            }
            .frame(width: 48, height: 48)
            Spacer(minLength: 12)
            VStack(alignment: .leading, spacing: 2) {
                Text(string(tile.titleKey))
                    .font(.pillie(18, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
                Text(string(isLoading ? "reminder_sound.add.cancel_import" : tile.detailKey))
                    .font(.pillie(14))
                    .foregroundStyle(PillieTheme.textMuted)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 156, alignment: .leading)
        .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: ReminderSoundAddColor.tileShadow, radius: 1, y: 1)
        .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Import

    /// Gets a file from the picker, then prepares it. One import at a time;
    /// tapping its tile again cancels it.
    private func runImport(
        _ tile: ReminderSoundAddTile,
        as source: CustomSoundSource,
        pick: @escaping () async throws -> URL
    ) {
        importTask?.cancel()
        withAnimation(PillieMotion.animation(for: .quick)) {
            importError = nil
            importing = tile
        }
        importTask = Task {
            do {
                let picked = try await pick()
                let draft = try await SoundImport.prepare(picked, source: source)
                if source == .video {
                    removePicked(picked)
                }
                guard !Task.isCancelled else {
                    SoundImport.discard(draft)
                    return
                }
                importing = nil
                onDraft(draft, tile)
            } catch is CancellationError {
                return
            } catch let error as SoundImportError {
                guard !Task.isCancelled else { return }
                show(error)
            } catch {
                guard !Task.isCancelled else { return }
                Self.logger.error("Pillie sound import failed \(source.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
                show(.failed)
            }
        }
    }

    private func show(_ error: SoundImportError) {
        withAnimation(PillieMotion.animation(for: .quick)) {
            importing = nil
            importError = error
        }
    }

    private func cancelImport() {
        importTask?.cancel()
        importTask = nil
        withAnimation(PillieMotion.animation(for: .quick)) { importing = nil }
    }

    private func removePicked(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            Self.logger.error("Pillie picked video not removed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func back() {
        cancelImport()
        onBack()
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}

/// The tile's glyph. The icon set has no microphone yet, so Record uses SF Symbols.
struct ReminderSoundTileIcon: View {
    let tile: ReminderSoundAddTile

    var body: some View {
        switch tile {
        case .record:
            Image(systemName: "mic.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
                .accessibilityHidden(true)
        case .video:
            PillieIcon(.photo, tone: .ink, size: 24)
        case .file:
            PillieIcon(.music, tone: .ink, size: 24)
        case .friend:
            PillieIcon(.chat, tone: .ink, size: 24)
        }
    }
}

enum ReminderSoundAddColor {
    static let grabber = Color(hex: "292524").opacity(0.18)
    static let tileShadow = Color(hex: "292524").opacity(0.05)
    static let message = Color.white.opacity(0.7)

    static func iconFill(_ tile: ReminderSoundAddTile) -> Color {
        switch tile {
        case .record: PillieTheme.coral
        case .video: PillieTheme.lavender
        case .file: PillieTheme.sage
        case .friend: PillieTheme.amberFaded
        }
    }
}

/// A video from Photos, copied out of the picker's temporary file before it goes.
private nonisolated struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let folder = SoundImport.workingDirectory
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let copy = folder.appendingPathComponent("\(UUID().uuidString)-picked.\(ext)")
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}
