import SwiftUI

/// Solo Leveling-style rarity tier, E (lowest) → S (highest).
enum ItemTier: String, Codable, CaseIterable, Comparable {
    case e = "E", d = "D", c = "C", b = "B", a = "A", s = "S"

    var rank: Int { Self.allCases.firstIndex(of: self)! }
    static func < (l: ItemTier, r: ItemTier) -> Bool { l.rank < r.rank }

    /// One uniform blue for every tier (rarity is shown by the letter, not hue).
    var color: Color { Sys.accent }
}

/// A static item definition loaded from `items.json` (read-only content).
struct Item: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let tier: ItemTier
    let description: String
    /// SF Symbol name; falls back to a generic cube if omitted in JSON.
    let icon: String?
    /// Maximum copies that can be held at once (nil/omitted = unlimited).
    let maxStack: Int?

    var symbol: String { icon ?? "cube.fill" }
}
