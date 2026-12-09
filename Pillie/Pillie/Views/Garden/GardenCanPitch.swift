import Foundation

/// What the can sheet says and offers (board section 15), worked out once from the offer, the
/// seeds she holds, the streak now and with every offered day covered, and whether today still
/// has a pill to take.
struct GardenCanPitch: Equatable {
    enum Body: Equatable {
        /// Fewer seeds than one can costs. `freeWay` says today's pill still fills the can.
        case short(seeds: Int, freeWay: Bool)
        /// One can keeps a streak of `streak` days.
        case keepsOne(streak: Int)
        /// Two cans keep a streak of `streak` days.
        case keepsTwo(streak: Int)
        /// Three missed days: the streak has ended, and a can keeps the plants alive tomorrow.
        case lastDay
        case streakEnded
    }

    enum Button: Equatable {
        /// "Buy for 10": the one can on offer.
        case buyOne
        /// "2 cans for 20" or "1 can for 10", beside the other count.
        case buy(cans: Int)
        /// Disabled: "4 more seeds".
        case short(missing: Int)

        /// Nil while it cannot be bought.
        var cans: Int? {
            switch self {
            case .buyOne: 1
            case .buy(let cans): cans
            case .short: nil
            }
        }
    }

    let body: Body
    let primary: Button
    /// The outlined button under the primary one, when two cans are on offer.
    let secondary: Button?

    var titleKey: String {
        if case .short = body { "garden.can.sheet.title.short" } else { "garden.can.sheet.title" }
    }

    var dismissKey: String {
        if case .short = body { "global.action.close" } else { "global.action.not_now" }
    }
}

extension GardenCanPitch {
    /// Cans keep the streak when covering every offered day makes it longer than it is now.
    /// `hasPillToTake` is false on a break or skipped day, and once today is on track.
    init(offer: CanOffer, seeds: Int, streakNow: Int, streakIfCovered: Int, hasPillToTake: Bool) {
        let price = Garden.canPrice
        guard seeds >= price else {
            body = .short(seeds: seeds, freeWay: hasPillToTake)
            primary = .short(missing: price - seeds)
            secondary = nil
            return
        }
        let holds = streakIfCovered > streakNow
        switch (holds, offer.missedDays) {
        case (true, 1):
            body = .keepsOne(streak: streakIfCovered)
            primary = .buyOne
            secondary = nil
        case (true, let cans):
            body = .keepsTwo(streak: streakIfCovered)
            let all = cans * price
            primary = seeds >= all ? .buy(cans: cans) : .buy(cans: 1)
            secondary = seeds >= all ? .buy(cans: 1) : .short(missing: all - seeds)
        case (false, Garden.fatalRun - 1):
            body = .lastDay
            primary = .buyOne
            secondary = nil
        case (false, _):
            body = .streakEnded
            primary = .buyOne
            secondary = nil
        }
    }
}
