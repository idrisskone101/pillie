import Foundation
import Testing

@testable import Pillie

struct IncomingLinkTests {
    @Test func aFileIsASoundFile() {
        let url = URL(fileURLWithPath: "/private/var/mobile/Documents/Inbox/Owl.m4a")
        #expect(IncomingLink(url) == .soundFile(url))
    }

    @Test func pillieRecordOpensTheRecorder() {
        #expect(IncomingLink(URL(string: "pillie://record")!) == .friendRecorder)
        #expect(IncomingLink(URL(string: "PILLIE://Record")!) == .friendRecorder)
    }

    @Test func theAppClipLinkOpensTheRecorder() {
        #expect(IncomingLink(URL(string: "https://appclip.apple.com/id?p=com.idrisskone.pillie.Clip")!) == .friendRecorder)
        #expect(IncomingLink(URL(string: "https://appclip.apple.com/id?p=com.idrisskone.pillie.Clip&from=owl")!) == .friendRecorder)
        #expect(IncomingLink(PillieAppStore.clipURL) == .friendRecorder)
    }

    @Test func anotherAppClipIsUnknown() {
        #expect(IncomingLink(URL(string: "https://appclip.apple.com/id?p=com.example.other.Clip")!) == .unknown)
        #expect(IncomingLink(URL(string: "https://appclip.apple.com/id?bundle=com.idrisskone.pillie.Clip")!) == .unknown)
        #expect(IncomingLink(URL(string: "https://example.com/id?=com.idrisskone.pillie.Clip")!) == .unknown)
    }

    #if DEBUG
    @Test func aDebugLinkStaysADebugLink() {
        let url = URL(string: "pillie://debug/sound-shared?preset=owl")!
        #expect(IncomingLink(url) == .debug(url))
    }
    #endif

    @Test func anythingElseIsUnknown() {
        #expect(IncomingLink(URL(string: "pillie://settings")!) == .unknown)
        #expect(IncomingLink(URL(string: "pillie:")!) == .unknown)
        #expect(IncomingLink(URL(string: "https://apps.apple.com/app/id6759352439")!) == .unknown)
    }
}

struct IncomingSoundDecisionTests {
    @Test func plusOpensTheSound() {
        #expect(IncomingSoundDecision.decide(isOnboarded: true, hasPlus: true) == .open)
    }

    @Test func freeShowsTheUpsell() {
        #expect(IncomingSoundDecision.decide(isOnboarded: true, hasPlus: false) == .upsell)
    }

    @Test func onboardingDropsTheFile() {
        #expect(IncomingSoundDecision.decide(isOnboarded: false, hasPlus: true) == .ignore)
        #expect(IncomingSoundDecision.decide(isOnboarded: false, hasPlus: false) == .ignore)
    }
}

struct SoundFileNameTests {
    @Test func aPathKeepsItsLastNameWithoutTheExtension() {
        #expect(SoundFileName.displayName(fromFileName: "../Owl  voice..memo.caf") == "Owl voice memo")
        #expect(SoundFileName.displayName(fromFileName: "C:\\Users\\me\\Voice memo.wav") == "Voice memo")
        #expect(SoundFileName.displayName(fromFileName: "Inbox/take_your_pill.m4a") == "take your pill")
    }

    @Test func codesAndCameraNamesFallBack() {
        #expect(SoundFileName.displayName(fromFileName: "PTT-20240101-WA0003.opus") == nil)
        #expect(SoundFileName.displayName(fromFileName: "IMG_1234.m4a") == nil)
        #expect(SoundFileName.displayName(fromFileName: "3F2504E0-4F89-11D3-9A0C-0305E82C3301.caf") == nil)
    }

    @Test func emojiAloneFallsBackAndEmojiWithWordsStays() {
        #expect(SoundFileName.displayName(fromFileName: "🦉🦉.m4a") == nil)
        #expect(SoundFileName.displayName(fromFileName: "🦉 hoot.m4a") == "🦉 hoot")
        #expect(SoundFileName.displayName(fromFileName: "👩‍👩‍👧 dinner.m4a") == "👩‍👩‍👧 dinner")
    }

    @Test func aLongNameStopsAtTheRowLimit() {
        let name = SoundFileName.displayName(fromFileName: String(repeating: "a", count: 200) + ".m4a")
        #expect(name == String(repeating: "a", count: 40))
    }

    @Test func emptyAndInvisibleNamesFallBack() {
        #expect(SoundFileName.displayName(fromFileName: "") == nil)
        #expect(SoundFileName.displayName(fromFileName: ".m4a") == nil)
        #expect(SoundFileName.displayName(fromFileName: "  ...  ") == nil)
    }

    @Test func invisibleCharactersGo() {
        #expect(SoundFileName.displayName(fromFileName: "\u{202E}evil.m4a") == "evil")
        #expect(SoundFileName.displayName(fromFileName: "Hoot\n\tnow.m4a") == "Hoot now")
    }

    @Test func aShareNameKeepsWordsAndDropsTheRest() {
        #expect(SoundFileName.shareBaseName(for: "Take your pill bestie!!", fallback: "Sound") == "Take your pill bestie")
        #expect(SoundFileName.shareBaseName(for: "../a/b:c", fallback: "Sound") == "a b c")
        #expect(SoundFileName.shareBaseName(for: "🦉", fallback: "Sound") == "Sound")
        #expect(SoundFileName.shareBaseName(for: "Don't forget", fallback: "Sound") == "Don't forget")
    }
}

struct PillieAppStoreTests {
    @Test func theLinkIsPilliesAppStorePage() {
        #expect(PillieAppStore.url.absoluteString == "https://apps.apple.com/app/id6759352439")
    }
}

struct SoundFileSweepTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func onlyItemsOlderThanADayGo() {
        let old = URL(fileURLWithPath: "/tmp/ReminderSoundShare/old")
        let fresh = URL(fileURLWithPath: "/tmp/ReminderSoundShare/fresh")
        let edge = URL(fileURLWithPath: "/Documents/Inbox/edge.m4a")
        let changed = [
            old: now.addingTimeInterval(-(24 * 60 * 60 + 1)),
            fresh: now.addingTimeInterval(-60),
            edge: now.addingTimeInterval(-24 * 60 * 60),
        ]
        #expect(SoundFileSweep.expired(changed, now: now) == [old])
    }

    @Test func aFileOpenedThisLaunchStays() {
        let opening = URL(fileURLWithPath: "/Documents/Inbox/Owl voice memo.caf")
        #expect(SoundFileSweep.expired([opening: now], now: now).isEmpty)
    }

    @Test func nothingToSweepIsNothing() {
        #expect(SoundFileSweep.expired([:], now: now).isEmpty)
    }
}
