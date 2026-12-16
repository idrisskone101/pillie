import Foundation
import Testing

@testable import Pillie

struct AppBlockingScreenTests {
    @Test func accessStagesWinOverPicks() {
        #expect(AppBlockingScreenContent.resolve(stage: .leadIn, hasSelection: true, isEnabled: true) == .leadIn)
        #expect(AppBlockingScreenContent.resolve(stage: .refused, hasSelection: true, isEnabled: true) == .refused)
    }

    @Test func nothingPickedHasNoSwitchWhateverTheSetting() {
        #expect(AppBlockingScreenContent.resolve(stage: .granted, hasSelection: false, isEnabled: true) == .nothingPicked)
        #expect(AppBlockingScreenContent.resolve(stage: .granted, hasSelection: false, isEnabled: false) == .nothingPicked)
    }

    @Test func picksFollowTheSwitch() {
        #expect(AppBlockingScreenContent.resolve(stage: .granted, hasSelection: true, isEnabled: true) == .picks(isOn: true))
        #expect(AppBlockingScreenContent.resolve(stage: .granted, hasSelection: true, isEnabled: false) == .picks(isOn: false))
    }

    @Test func aRefusedInstallAskingAgainShowsItsPicks() {
        #expect(AppBlockingScreenContent.resolve(stage: .requesting, hasSelection: true, isEnabled: true) == .picks(isOn: true))
    }

    @Test func closingThePickerSaves() {
        #expect(BlockedAppsPickerClose.detect(wasShown: true, isShown: false, hasSelection: true) == BlockedAppsPickerClose(hasSelection: true))
    }

    @Test func openingThePickerSavesNothing() {
        #expect(BlockedAppsPickerClose.detect(wasShown: false, isShown: true, hasSelection: true) == nil)
    }

    @Test func anEmptyCloseIsSavedButNotCountedAsSetUp() {
        let close = BlockedAppsPickerClose.detect(wasShown: true, isShown: false, hasSelection: false)
        #expect(close?.hasSelection == false)
        #expect(close?.countsAsConfigured == false)
    }

    @Test func aRealSelectionCountsAsSetUp() {
        #expect(BlockedAppsPickerClose.detect(wasShown: true, isShown: false, hasSelection: true)?.countsAsConfigured == true)
    }

    private let english = Locale(identifier: "en")

    @Test func oneAppTakesTheSingularVerb() {
        let one = BlockerSelectionState(applicationCount: 1, categoryCount: 0)
        #expect(AppBlockingCardWords.title(one, isOn: true, locale: english) == "1 app\nwaits for you")
    }

    @Test func appsAndCategoriesTakeThePluralVerb() {
        let many = BlockerSelectionState(applicationCount: 4, categoryCount: 2)
        #expect(AppBlockingCardWords.title(many, isOn: true, locale: english) == "4 apps and 2 categories\nwait for you")
    }

    @Test func offCardSaysBlockingIsOff() {
        let many = BlockerSelectionState(applicationCount: 4, categoryCount: 2)
        #expect(AppBlockingCardWords.title(many, isOn: false, locale: english) == "Blocking is off")
    }

    @Test func detailCarriesTheReminderTime() {
        #expect(AppBlockingCardWords.detail(reminderTime: "8:00 AM", isOn: true, locale: english)
            == "They pause at 8:00 AM and open again once you’ve checked in.")
        #expect(AppBlockingCardWords.detail(reminderTime: "8:00 AM", isOn: false, locale: english)
            == "Nothing pauses at 8:00 AM. Your picks are saved for when you turn it back on.")
    }
}
