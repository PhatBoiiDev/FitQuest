import SwiftUI
import SwiftData

/// The two reward chests. Each rolls a tier from its own weighted table, then a
/// random item of that tier is drawn from the catalog.
enum ChestType: String, Codable, CaseIterable {
    case normal, special

    var title: String { self == .normal ? "Normal Chest" : "Special Chest" }
    var icon: String { self == .normal ? "shippingbox.fill" : "gift.fill" }
    /// Normal chest stays System blue; the Special chest carries the arcane
    /// purple (it is the rarer drop source). One-line revert: `Sys.accent`.
    var color: Color { self == .normal ? Sys.accent : Sys.arcane }

    /// Relative drop weights per tier. The distribution leans toward the
    /// uncommon (D/C) tiers, and the rare tiers (B/A/S) are deliberately scarce.
    var weights: [ItemTier: Double] {
        switch self {
        // Peaks at D; B+ rare, S very rare.
        case .normal:  return [.e: 30, .d: 38, .c: 22, .b: 7,  .a: 2.4, .s: 0.6]
        // Peaks at C, then B; B/A/S still the rarer end.
        case .special: return [.e: 10, .d: 18, .c: 34, .b: 26, .a: 9,   .s: 3]
        }
    }

    /// Weighted random tier roll.
    func rollTier() -> ItemTier {
        let total = weights.values.reduce(0, +)
        var r = Double.random(in: 0..<max(total, 0.0001))
        for tier in ItemTier.allCases {
            let w = weights[tier] ?? 0
            if r < w { return tier }
            r -= w
        }
        return .e
    }
}

/// The result of opening a chest (item may be nil if the catalog is empty).
struct ChestReward: Equatable {
    let chest: ChestType
    let tier: ItemTier
    let item: Item?
    let isNew: Bool
}

/// Stateless engine: opening rolls a reward and writes it into the inventory.
struct ChestSystem {
    let context: ModelContext

    func open(_ chest: ChestType) -> ChestReward {
        let tier = chest.rollTier()
        // Prefer an item of the rolled tier; fall back to any item if that tier
        // is empty so a sparse catalog still yields a reward.
        var pool = ItemCatalog.items(tier: tier)
        if pool.isEmpty { pool = ItemCatalog.all }
        guard let item = pool.randomElement() else {
            return ChestReward(chest: chest, tier: tier, item: nil, isNew: false)
        }
        let isNew = addToInventory(item)
        return ChestReward(chest: chest, tier: item.tier, item: item, isNew: isNew)
    }

    /// Adds the item to inventory, returns true if it's the first one owned.
    @discardableResult
    private func addToInventory(_ item: Item) -> Bool {
        let id = item.id
        let descriptor = FetchDescriptor<InventoryItem>(predicate: #Predicate { $0.itemID == id })
        if let existing = try? context.fetch(descriptor).first {
            // Respect the item's stack cap (extra drops are simply lost).
            if let cap = item.maxStack, existing.count >= cap { return false }
            existing.count += 1
            return false
        }
        context.insert(InventoryItem(itemID: item.id, tier: item.tier.rawValue))
        return true
    }
}
