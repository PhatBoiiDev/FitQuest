import Foundation

/// A backend-agnostic snapshot of the player's *syncable* data. This is the DTO
/// that crosses the network — intentionally decoupled from the SwiftData
/// `@Model` types so the storage layer and the wire format can evolve apart.
struct RemoteSnapshot: Codable, Equatable {
    var playerName: String
    var totalPoints: Int
    var currentStreak: Int
    var longestStreak: Int
    var strength: Int
    var vitality: Int
    var agility: Int
    var intelligence: Int
    var perception: Int
    var availableStatPoints: Int
    var unlockedAchievements: [String]
    var inventory: [RemoteItem]
    var updatedAt: Date

    struct RemoteItem: Codable, Equatable {
        var itemID: String
        var count: Int
    }
}

/// The swappable seam for remote persistence (Supabase table today, your own
/// server later). Conflict resolution lives in a future `SyncController` that
/// reconciles this with the local SwiftData store — not implemented yet.
protocol SyncBackend {
    func fetch(userID: String) async throws -> RemoteSnapshot?
    func save(_ snapshot: RemoteSnapshot, userID: String) async throws
}

/// No-op stand-in: the app runs fully offline (SwiftData is the source of truth)
/// until a real sync backend is wired in.
struct LocalSyncBackend: SyncBackend {
    func fetch(userID: String) async throws -> RemoteSnapshot? { nil }
    func save(_ snapshot: RemoteSnapshot, userID: String) async throws { /* no-op */ }
}

// Supabase version (sketch — fill in when ready):
//
// struct SupabaseSyncBackend: SyncBackend {
//     let client: SupabaseClient
//     func fetch(userID: String) async throws -> RemoteSnapshot? {
//         try await client.from("player_state").select().eq("user_id", value: userID)
//             .single().execute().value
//     }
//     func save(_ snapshot: RemoteSnapshot, userID: String) async throws {
//         try await client.from("player_state").upsert(/* row from snapshot */).execute()
//     }
// }
