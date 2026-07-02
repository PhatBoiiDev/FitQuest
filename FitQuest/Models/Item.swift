import SwiftUI

/// Solo Leveling-style rarity tier, E (lowest) → S (highest).
enum ItemTier: String, Codable, CaseIterable, Comparable {
    case e = "E", d = "D", c = "C", b = "B", a = "A", s = "S"

    var rank: Int { Self.allCases.firstIndex(of: self)! }
    static func < (l: ItemTier, r: ItemTier) -> Bool { l.rank < r.rank }

    /// E–B tiers share the uniform System blue; the rare tiers (A/S) carry the
    /// arcane purple, giving purple its Solo Leveling "rare/monarch" meaning.
    /// Reverting a tier to blue is a one-line change here.
    var color: Color {
        switch self {
        case .a, .s: return Sys.arcane
        default:     return Sys.accent
        }
    }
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
