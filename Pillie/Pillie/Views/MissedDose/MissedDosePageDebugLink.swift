#if DEBUG
import Foundation

/// `pillie://debug/missed-dose/page?country=CA&label=pill&n=17&ago=1` opens the missed dose
/// page for QA, and turns `MissedDoseSwitch` on.
///
/// - `label`: pill, pills, new_pack, patch, patch_off, new_patch, ring_out, new_ring,
///   your_pill, your_patch, your_ring. Default pill.
/// - `n`: the pill or patch number (default 17, or 2 for a patch). `first` and `last` for pills.
/// - `ago`: how many days back the dose was due (default 1).
/// - `country`: an alpha-2 code, or `none` for no country. Left out, the live country is read.
/// - `lang` is the app-wide language parameter.
enum MissedDosePageDebugLink {
    static func request(_ url: URL, now: Date, calendar: Calendar) -> MissedDosePageRequest {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.last { $0.name == name }?.value }
        func int(_ name: String, _ fallback: Int) -> Int { value(name).flatMap(Int.init) ?? fallback }
        let day = calendar.date(byAdding: .day, value: -int("ago", 1), to: now) ?? now

        let label: MissedDosePageLabel = switch value("label") ?? "pill" {
        case "pills": .pills(first: int("first", 16), last: int("last", 17))
        case "new_pack": .newPack(due: day)
        case "patch": .patch(number: int("n", 2), due: day)
        case "patch_off": .patchOff(due: day)
        case "new_patch": .newPatch(due: day)
        case "ring_out": .ringOut(due: day)
        case "new_ring": .newRing(due: day)
        case "your_pill": .yourPill
        case "your_patch": .yourPatch
        case "your_ring": .yourRing
        default: .pill(number: int("n", 17), day: day)
        }
        let country: MissedDosePageRequest.CountryChoice = switch value("country") {
        case nil: .live
        case "none"?: .pinned(nil)
        case let code?: .pinned(code.uppercased())
        }
        MissedDoseSwitch.isOn = true
        return MissedDosePageRequest(label: label, country: country)
    }
}
#endif
