import Foundation
import SwiftData

/// A stack of an owned item in the player's inventory. References an `Item`
/// definition by id (see `ItemCatalog`).
@Model
final class InventoryItem {
    @Attribute(.unique) var itemID: String
    /// Cached tier raw value ("E"…"S") for sorting/coloring without a catalog lookup.
    var tier: String
    var count: Int
    var dateObtained: Date

    init(itemID: String, tier: String, count: Int = 1, dateObtained: Date = .now) {
        self.itemID = itemID
        self.tier = tier
        self.count = count
        self.dateObtained = dateObtained
    }

    /// The matching catalog definition, if it still exists.
    var definition: Item? { ItemCatalog.item(id: itemID) }
}
