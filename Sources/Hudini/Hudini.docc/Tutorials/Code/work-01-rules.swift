import Foundation

/// What the stand has. Money is in cents, so it always adds up.
struct Stand {
    var money = 500
    var cups = 8
    var price = 100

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
}

/// Writes cents as dollars, such as $1.25.
func dollars(_ cents: Int) -> String {
    String(format: "$%.2f", Double(cents) / 100)
}
