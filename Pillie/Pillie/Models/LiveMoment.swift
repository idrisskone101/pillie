import Foundation

/// The day a rule treats as today, the instant it is read at, and the calendar both are read
/// in. On Home `today` is the dose day still open (`PillStore.today`), which is not always
/// civil today, so a rule that needs one of the three needs the others to agree with it.
struct LiveMoment {
    let today: Date
    let now: Date
    var calendar = Calendar.current
}
