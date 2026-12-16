//
//  IncomingSoundFile.swift
//  Pillie
//

import Foundation
import os

/// A sound file someone opened in Pillie, on its way to Settings > Reminder
/// sound. Settings may not exist yet when the file arrives, so the request
/// waits here until Settings and the sheet take it.
enum IncomingSoundFile {
    enum Request: Equatable {
        /// Open the sheet on this file.
        case file(URL)
        /// Show the Reminder sound upsell.
        case upsell
    }

    private(set) static var pending: Request?

    nonisolated private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    static func receive(_ url: URL, decision: IncomingSoundDecision) {
        switch decision {
        case .open:
            if case .file(let earlier) = pending { discardCopy(earlier) }
            pending = .file(url)
        case .upsell:
            discardCopy(url)
            pending = .upsell
        case .ignore:
            discardCopy(url)
            logger.info("Pillie ignored a sound file opened during onboarding")
            return
        }
        NotificationCenter.default.post(name: .pillieOpenTab, object: PillieTab.settings)
        NotificationCenter.default.post(name: .pillieIncomingSoundFile, object: nil)
    }

    /// Settings takes the upsell; the sheet takes the file.
    static func takeUpsell() -> Bool {
        guard pending == .upsell else { return false }
        pending = nil
        return true
    }

    static func takeFile() -> URL? {
        guard case .file(let url) = pending else { return nil }
        pending = nil
        return url
    }

    /// Reads the file into a draft through the same import as Pick a file,
    /// then deletes the copy the system handed over, whatever happened.
    static func prepare(_ url: URL) async throws -> SoundDraft {
        defer { discardCopy(url) }
        var draft = try await SoundImport.prepare(url, source: .shared)
        draft.name = SoundFileName.displayName(fromFileName: url.lastPathComponent) ?? ""
        return draft
    }

    /// Deletes Pillie's copy of an opened file. Only the Inbox the system
    /// copies into and the temporary folder count as Pillie's; a file
    /// anywhere else is left alone.
    nonisolated static func discardCopy(_ url: URL) {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        let owned = [
            URL.documentsDirectory.appendingPathComponent("Inbox", isDirectory: true),
            FileManager.default.temporaryDirectory,
        ].map { $0.standardizedFileURL.resolvingSymlinksInPath().path + "/" }
        guard owned.contains(where: path.hasPrefix) else {
            logger.error("Pillie kept an opened file outside its own folders")
            return
        }
        do {
            try FileManager.default.removeItem(at: url)
        } catch CocoaError.fileNoSuchFile {
            return
        } catch {
            logger.error("Pillie could not delete an opened sound file: \(error.localizedDescription, privacy: .public)")
        }
    }
}

extension Notification.Name {
    static let pillieIncomingSoundFile = Notification.Name("pillieIncomingSoundFile")
}
