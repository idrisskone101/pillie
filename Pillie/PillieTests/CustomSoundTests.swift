import Foundation
import Testing

@testable import Pillie

struct SoundTrimTests {
    @Test func aShortClipStartsWhole() {
        #expect(SoundTrim.initial(duration: 13) == 0...13)
    }

    @Test func aLongClipStartsOnItsFirstThirtySeconds() {
        #expect(SoundTrim.initial(duration: 95) == 0...30)
    }

    @Test func theStartHandleStopsHalfASecondBeforeTheEnd() {
        #expect(SoundTrim.clamp(9.9...10, editing: .start, duration: 20) == 9.5...10)
    }

    @Test func theStartHandleCannotLeaveTheClip() {
        #expect(SoundTrim.clamp(-3...10, editing: .start, duration: 20) == 0...10)
    }

    @Test func theStartHandleStopsThirtySecondsBeforeTheEnd() {
        #expect(SoundTrim.clamp(5...50, editing: .start, duration: 60) == 20...50)
    }

    @Test func theEndHandleStopsHalfASecondAfterTheStart() {
        #expect(SoundTrim.clamp(4...4.2, editing: .end, duration: 20) == 4...4.5)
    }

    @Test func theEndHandleStopsAtThirtySecondsOrTheClipsEnd() {
        #expect(SoundTrim.clamp(10...55, editing: .end, duration: 60) == 10...40)
        #expect(SoundTrim.clamp(10...25, editing: .end, duration: 20) == 10...20)
    }

    @Test func theWindowSlidesWithoutChangingLength() {
        #expect(SoundTrim.clamp(12...25, editing: .window, duration: 20) == 7...20)
        #expect(SoundTrim.clamp(-2...4, editing: .window, duration: 20) == 0...6)
    }

    @Test func aClipShorterThanHalfASecondKeepsAll() {
        #expect(SoundTrim.clamp(0.1...0.2, editing: .window, duration: 0.3) == 0...0.3)
    }
}

struct SoundEffectTests {
    @Test func eachEffectHasItsSettings() {
        #expect(SoundEffect.normal.parameters == SoundEffect.Parameters())
        #expect(SoundEffect.chipmunk.parameters == SoundEffect.Parameters(pitchCents: 700, tail: 0.15))
        #expect(SoundEffect.deep.parameters == SoundEffect.Parameters(pitchCents: -600, tail: 0.15))
        #expect(SoundEffect.echo.parameters == SoundEffect.Parameters(delay: 0.25, feedback: 35, wetDryMix: 35, tail: 1.2))
    }

    @Test func theChipsReadInOrder() {
        #expect(SoundEffect.allCases.map(\.rawValue) == ["normal", "chipmunk", "deep", "echo"])
    }
}

struct CustomSoundNameTests {
    @Test func aTypedNameIsTrimmed() {
        #expect(CustomSound.resolvedName("  Take your pill, bestie \n", fallback: "My sound") == "Take your pill, bestie")
    }

    @Test func anEmptyNameTakesTheFallback() {
        #expect(CustomSound.resolvedName("   ", fallback: "My sound") == "My sound")
    }

    @Test func aLongNameStopsAtFortyCharacters() {
        let typed = String(repeating: "a", count: 45)
        #expect(CustomSound.resolvedName(typed, fallback: "My sound") == String(repeating: "a", count: 40))
    }
}

struct CustomSoundIndexTests {
    private let older = CustomSound(
        id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
        name: "Take your pill, bestie",
        duration: 13,
        source: .record,
        createdAt: Date(timeIntervalSince1970: 1_796_601_600)
    )
    private let newer = CustomSound(
        id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
        name: "Trombone",
        duration: 4.5,
        source: .video,
        createdAt: Date(timeIntervalSince1970: 1_796_688_000)
    )

    @Test func theIndexRoundTrips() throws {
        let index = CustomSoundIndex(sounds: [newer, older])
        let data = try JSONEncoder().encode(index)
        #expect(try JSONDecoder().decode(CustomSoundIndex.self, from: data) == index)
    }

    @Test func anUnknownSourceReadsAsAFile() throws {
        let json = #"{"sounds":[{"id":"11111111-1111-1111-1111-111111111111","name":"Hi","duration":2,"source":"hologram","createdAt":0}]}"#
        let index = try JSONDecoder().decode(CustomSoundIndex.self, from: Data(json.utf8))
        #expect(index.sounds.map(\.source) == [.file])
        #expect(index.sounds.map(\.name) == ["Hi"])
    }

    @Test func loadingKeepsEntriesWithFilesNewestFirst() {
        let reconcile = CustomSoundReconcile(
            index: [older, newer],
            fileNames: [
                "11111111-1111-1111-1111-111111111111.caf",
                "22222222-2222-2222-2222-222222222222.caf",
            ]
        )
        #expect(reconcile.kept == [newer, older])
        #expect(reconcile.dropped.isEmpty)
        #expect(reconcile.orphans.isEmpty)
    }

    @Test func loadingDropsEntriesWhoseFileIsGone() {
        let reconcile = CustomSoundReconcile(
            index: [older, newer],
            fileNames: ["22222222-2222-2222-2222-222222222222.caf"]
        )
        #expect(reconcile.kept == [newer])
        #expect(reconcile.dropped == [older])
    }

    @Test func loadingFindsSoundFilesNoEntryNames() {
        let reconcile = CustomSoundReconcile(
            index: [older],
            fileNames: [
                "11111111-1111-1111-1111-111111111111.caf",
                "33333333-3333-3333-3333-333333333333.caf",
                "notes.txt",
                "soft_chime.caf",
            ]
        )
        #expect(reconcile.kept == [older])
        #expect(reconcile.orphans == ["33333333-3333-3333-3333-333333333333.caf"])
    }

    @Test func aRepeatedEntryIsKeptOnce() {
        let reconcile = CustomSoundReconcile(
            index: [older, older],
            fileNames: ["11111111-1111-1111-1111-111111111111.caf"]
        )
        #expect(reconcile.kept == [older])
    }
}

struct ReminderSoundRemovalTests {
    private let mine = ReminderSoundChoice.custom(UUID(uuidString: "11111111-1111-1111-1111-111111111111")!)

    private func settings(_ change: (inout ReminderSoundSettings) -> Void) -> ReminderSoundSettings {
        var settings = ReminderSoundSettings()
        change(&settings)
        return settings
    }

    @Test func aRemovedFirstSoundFallsBackToTheIPhoneSound() {
        let next = settings { $0.first = mine }.removing(mine)
        #expect(next.first == .system)
    }

    @Test func aRemovedSoundLeavesTheMix() {
        let next = settings {
            $0.isShuffling = true
            $0.mix = [mine, .preset(.honk)]
        }.removing(mine)
        #expect(next.mix == [.preset(.honk)])
        #expect(next.isShuffling)
    }

    @Test func emptyingTheMixTurnsShuffleOff() {
        let next = settings {
            $0.first = .preset(.owl)
            $0.isShuffling = true
            $0.mix = [mine]
        }.removing(mine)
        #expect(next.mix.isEmpty)
        #expect(!next.isShuffling)
        #expect(next.first == .preset(.owl))
    }

    @Test func aRemovedFollowUpSoundFollowsTheFirstAgain() {
        let next = settings { $0.followUp = .choice(mine) }.removing(mine)
        #expect(next.followUp == .sameAsFirst)
    }

    @Test func removingAnUnusedSoundChangesNothing() {
        let before = settings {
            $0.first = .preset(.kalimba)
            $0.followUp = .choice(.preset(.honk))
        }
        #expect(before.removing(mine) == before)
    }
}
