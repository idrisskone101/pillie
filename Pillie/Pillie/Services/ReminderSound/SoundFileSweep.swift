//
//  SoundFileSweep.swift
//  Pillie
//

import Foundation
import os

/// Empties what reminder sounds leave behind when the app is killed midway:
/// files opened in Pillie (`Documents/Inbox`), drafts, and shared `.m4a`s.
/// It runs at launch and takes only items more than a day old, so a file
/// arriving through "Open in Pillie" on this very launch is never touched.
nonisolated enum SoundFileSweep {
    static let maxAge: TimeInterval = 24 * 60 * 60

    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    static var folders: [URL] {
        [
            URL.documentsDirectory.appendingPathComponent("Inbox", isDirectory: true),
            SoundImport.workingDirectory,
            SoundShareFile.directory,
        ]
    }

    /// The items to delete: those last changed more than `maxAge` before `now`.
    static func expired(_ changed: [URL: Date], now: Date) -> [URL] {
        changed
            .filter { now.timeIntervalSince($0.value) > maxAge }
            .map(\.key)
            .sorted { $0.path < $1.path }
    }

    @concurrent
    static func run(now: Date) async {
        for folder in folders {
            for url in expired(changeDates(in: folder), now: now) {
                do {
                    try FileManager.default.removeItem(at: url)
                } catch {
                    logger.error("Pillie sound sweep kept \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
                }
            }
        }
    }

    /// When each item in `folder` was last changed. A copy keeps its
    /// source's modification date, so the later of that and the attribute
    /// change date (set when the file is copied in) counts.
    private static func changeDates(in folder: URL) -> [URL: Date] {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .attributeModificationDateKey]
        guard FileManager.default.fileExists(atPath: folder.path) else { return [:] }
        let items: [URL]
        do {
            items = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))
        } catch {
            logger.error("Pillie sound sweep could not list a folder: \(error.localizedDescription, privacy: .public)")
            return [:]
        }
        var dates: [URL: Date] = [:]
        for url in items {
            let values = try? url.resourceValues(forKeys: keys)
            let latest = [values?.contentModificationDate, values?.attributeModificationDate].compactMap { $0 }.max()
            // An item with no readable date is left for a later launch.
            if let latest { dates[url] = latest }
        }
        return dates
    }
}
