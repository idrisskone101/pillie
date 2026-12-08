import Foundation
import Testing

@testable import Pillie

struct ReminderSoundTests {
    /// Local midnights, UTC: Mon 7, Tue 8 and Wed 9 December 2026.
    private let dec7 = 1_796_601_600
    private let dec8 = 1_796_688_000
    private let dec9 = 1_796_774_400

    private func settings(_ change: (inout ReminderSoundSettings) -> Void) -> ReminderSoundSettings {
        var settings = ReminderSoundSettings()
        change(&settings)
        return settings
    }

    @Test func aSingleSoundPlaysEveryDayForBothReminders() {
        let sound = settings { $0.first = .preset(.kalimba) }

        #expect(sound.choice(for: .first, dueDayEpoch: dec7) == .preset(.kalimba))
        #expect(sound.choice(for: .first, dueDayEpoch: dec9) == .preset(.kalimba))
        #expect(sound.choice(for: .followUp, dueDayEpoch: dec8) == .preset(.kalimba))
    }

    @Test func theDefaultIsTheIPhoneSound() {
        #expect(ReminderSoundSettings().choice(for: .first, dueDayEpoch: dec7) == .system)
        #expect(ReminderSoundSettings().choice(for: .followUp, dueDayEpoch: dec7) == .system)
    }

    @Test func shuffleWalksTheMixInPickerOrderOneSoundADay() {
        let sound = settings {
            $0.first = .preset(.marimba)
            $0.isShuffling = true
            $0.mix = [.preset(.honk), .preset(.softChime), .preset(.owl)]
        }

        #expect(sound.choice(for: .first, dueDayEpoch: dec7) == .preset(.owl))
        #expect(sound.choice(for: .first, dueDayEpoch: dec8) == .preset(.honk))
        #expect(sound.choice(for: .first, dueDayEpoch: dec9) == .preset(.softChime))
        // A reschedule later the same day asks again and gets the same answer.
        #expect(sound.choice(for: .first, dueDayEpoch: dec8) == .preset(.honk))
    }

    @Test func shuffleWithAnEmptyMixPlaysTheFirstSound() {
        let sound = settings {
            $0.first = .preset(.boing)
            $0.isShuffling = true
        }

        #expect(sound.choice(for: .first, dueDayEpoch: dec8) == .preset(.boing))
    }

    @Test func aMixIsIgnoredWhileShuffleIsOff() {
        let sound = settings {
            $0.first = .preset(.boing)
            $0.mix = [.preset(.honk), .preset(.owl)]
        }

        #expect(sound.choice(for: .first, dueDayEpoch: dec8) == .preset(.boing))
    }

    @Test func followUpsSameAsFirstPlayThatDaysShuffledSound() {
        let sound = settings {
            $0.isShuffling = true
            $0.mix = [.preset(.honk), .preset(.softChime), .preset(.owl)]
        }

        #expect(sound.choice(for: .followUp, dueDayEpoch: dec7) == .preset(.owl))
        #expect(sound.choice(for: .followUp, dueDayEpoch: dec8) == .preset(.honk))
    }

    @Test func anExplicitFollowUpSoundIgnoresShuffle() {
        let sound = settings {
            $0.isShuffling = true
            $0.mix = [.preset(.honk), .preset(.softChime)]
            $0.followUp = .choice(.preset(.sadTrombone))
        }

        #expect(sound.choice(for: .followUp, dueDayEpoch: dec7) == .preset(.sadTrombone))
        #expect(sound.choice(for: .followUp, dueDayEpoch: dec8) == .preset(.sadTrombone))
    }

    @Test func daylightSavingChangesNeverRepeatADay() {
        // Local midnights around a clock change: Berlin 29 March 2026,
        // Auckland 5 April 2026, Adak 8 March 2026, Chatham 5 April 2026.
        let runs: [[Int]] = [
            [1_774_652_400, 1_774_738_800, 1_774_821_600],
            [1_775_214_000, 1_775_300_400, 1_775_390_400],
            [1_772_877_600, 1_772_964_000, 1_773_046_800],
            [1_775_211_300, 1_775_297_700, 1_775_387_700],
        ]
        for run in runs {
            let days = run.map(ReminderSoundSettings.dayNumber)
            #expect(days[1] == days[0] + 1)
            #expect(days[2] == days[1] + 1)
        }
    }

    @Test func dueReminderKindsMapToTheirSlot() {
        #expect(ReminderSoundSlot(.base) == .first)
        #expect(ReminderSoundSlot(.snooze) == .first)
        #expect(ReminderSoundSlot(.newPack) == .first)
        #expect(ReminderSoundSlot(.retry) == .followUp)
    }

    @Test func settingsSurviveARoundTrip() throws {
        let id = UUID(uuidString: "6F9619FF-8B86-D011-B42D-00C04FC964FF")!
        let original = settings {
            $0.first = .custom(id)
            $0.isShuffling = true
            $0.mix = [.system, .preset(.waterDrop), .custom(id)]
            $0.followUp = .choice(.preset(.honk))
        }

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ReminderSoundSettings.self, from: data)

        #expect(decoded == original)
        #expect(String(decoding: data, as: UTF8.self).contains("\"preset:water_drop\""))
        #expect(String(decoding: data, as: UTF8.self).contains("\"custom:6F9619FF-8B86-D011-B42D-00C04FC964FF\""))
    }

    @Test func anUnknownSoundReadsAsTheIPhoneSound() throws {
        let json = #"{"first":"preset:kazoo","isShuffling":true,"mix":["preset:owl","custom:nope","bogus"],"followUp":"preset:retired"}"#
        let decoded = try JSONDecoder().decode(ReminderSoundSettings.self, from: Data(json.utf8))

        #expect(decoded.first == .system)
        #expect(decoded.isShuffling)
        #expect(decoded.mix == [.preset(.owl), .system])
        #expect(decoded.followUp == .choice(.system))
    }

    @Test func missingFieldsKeepTheirDefaults() throws {
        let decoded = try JSONDecoder().decode(ReminderSoundSettings.self, from: Data(#"{"first":"preset:owl"}"#.utf8))

        #expect(decoded.first == .preset(.owl))
        #expect(decoded.isShuffling == false)
        #expect(decoded.mix.isEmpty)
        #expect(decoded.followUp == .sameAsFirst)
    }

    @Test func soundFilesResolveToTheirNames() {
        let id = UUID(uuidString: "6F9619FF-8B86-D011-B42D-00C04FC964FF")!

        #expect(ReminderSoundFile.name(for: .system) == nil)
        #expect(ReminderSoundFile.name(for: .preset(.rubberDuck)) == "rubber_duck.caf")
        #expect(ReminderSoundFile.name(for: .custom(id), customSoundExists: { _ in true })
            == "6F9619FF-8B86-D011-B42D-00C04FC964FF.caf")
        #expect(ReminderSoundFile.name(for: .custom(id), customSoundExists: { _ in false }) == nil)
    }

    @Test func everyGroupListsItsSoundsInOrder() {
        #expect(PresetSoundGroup.calm.sounds == [.softChime, .musicBox, .harpGlint, .kalimba, .marimba, .singingBowl])
        #expect(PresetSoundGroup.nature.sounds == [.songbird, .waterDrop, .windChimes, .owl])
        #expect(PresetSoundGroup.cute.sounds == [.bubblePop, .kittenMew, .puppyYip])
        #expect(PresetSoundGroup.funny.sounds == [.honk, .dramaticSting, .rubberDuck, .boing, .slideWhistle, .sadTrombone])
    }

    @Test func pickingARowSetsTheSoundForItsTab() {
        let start = ReminderSoundSettings()

        #expect(start.selecting(.preset(.owl), on: .first).first == .preset(.owl))
        #expect(start.selecting(.preset(.owl), on: .first).followUp == .sameAsFirst)
        #expect(start.selecting(.preset(.honk), on: .followUps).followUp == .choice(.preset(.honk)))
        #expect(start.selecting(.preset(.honk), on: .followUps).followingFirst().followUp == .sameAsFirst)
    }

    @Test func shuffleStartsWithTheCurrentSoundAndKeepsOne() {
        let shuffling = settings { $0.first = .preset(.marimba) }.shuffling(true)
        #expect(shuffling.mix == [.preset(.marimba)])
        #expect(shuffling.isSelected(.preset(.marimba), on: .first))

        let two = shuffling.selecting(.preset(.owl), on: .first)
        #expect(two.mix == [.preset(.marimba), .preset(.owl)])
        #expect(two.first == .preset(.marimba))

        let one = two.selecting(.preset(.marimba), on: .first)
        #expect(one.mix == [.preset(.owl)])
        #expect(one.selecting(.preset(.owl), on: .first).mix == [.preset(.owl)])

        let off = one.shuffling(false)
        #expect(off.isShuffling == false)
        #expect(off.mix == [.preset(.owl)])
        #expect(off.isSelected(.preset(.marimba), on: .first))
    }

    @Test func theSettingsRowNamesTheFirstSoundOrShuffle() {
        let english = Locale(identifier: "en")

        #expect(ReminderSoundNames.firstReminder(ReminderSoundSettings(), locale: english) == "iPhone default")
        #expect(ReminderSoundNames.firstReminder(settings { $0.first = .preset(.dramaticSting) }, locale: english)
            == "Dramatic sting")
        #expect(ReminderSoundNames.firstReminder(ReminderSoundSettings().shuffling(true), locale: english) == "Shuffle")
    }

    @Test func aNewSoundRewritesThePendingReminder() {
        typealias Wording = NotificationManager.ReminderWording
        let existing = [
            "a": Wording(title: "Time for your pill", body: "Take today’s pill.", sound: "soft_chime.caf"),
            "b": Wording(title: "Time for your pill", body: "Take today’s pill.", sound: "honk.caf"),
            "c": Wording(title: "Time for your pill", body: "Take today’s pill."),
        ]
        let new = [
            "a": Wording(title: "Time for your pill", body: "Take today’s pill.", sound: "honk.caf"),
            "b": Wording(title: "Time for your pill", body: "Take today’s pill.", sound: "honk.caf"),
            "c": Wording(title: "Time for your pill", body: "Take today’s pill.", sound: "owl.caf"),
        ]

        #expect(NotificationManager.rewordedReminderIDs(existing: existing, new: new) == ["a", "c"])
    }
}
