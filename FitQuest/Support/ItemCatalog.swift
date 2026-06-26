import Foundation

/// Loads and serves the item catalog from the bundled `items.json`.
enum ItemCatalog {
    static let all: [Item] = load()

    private static func load() -> [Item] {
        guard let url = Bundle.main.url(forResource: "items", withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            return []
        }
        do {
            return try JSONDecoder().decode([Item].self, from: data)
        } catch {
            assertionFailure("items.json failed to decode: \(error)")
            return []
        }
    }

    static func items(tier: ItemTier) -> [Item] { all.filter { $0.tier == tier } }
    static func item(id: String) -> Item? { all.first { $0.id == id } }
}
