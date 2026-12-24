import Foundation

/// What the stand has. Money is in cents, so it always adds up.
struct Stand {
    var money = 500
    var cups = 8
    var price = 100

    /// Low enough to sell, and high enough that a batch always pays for
    /// the next one.
    static let prices = 25...300
    static let batch = 10
    static let batchCost = 200

    var canSqueeze: Bool {
        money >= Self.batchCost
    }

    /// Buys lemons and makes a batch, if there's money for it.
    mutating func squeeze() {
        guard canSqueeze else {
            return
        }
        money -= Self.batchCost
        cups += Self.batch
    }

    /// Seconds until the next customer. A low price brings them sooner.
    var wait: Double {
        1 + Double(price) / 50
    }

    /// Sells a cup, and returns whether there was one.
    @discardableResult mutating func serve() -> Bool {
        guard cups > 0 else {
            return false
        }
        cups -= 1
        money += price
        return true
    }
}

/// Writes cents as dollars, such as $1.25.
func dollars(_ cents: Int) -> String {
    String(format: "$%.2f", Double(cents) / 100)
}
