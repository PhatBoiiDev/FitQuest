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
    var normalChests: Int
    var specialChests: Int
    var lastDailyChestDate: Date?
    var unlockedAchievements: [String]
    var inventory: [RemoteItem]
    var updatedAt: Date

    struct RemoteItem: Codable, Equatable {
        var itemID: String
        /// Cached tier raw value ("E"…"S") so a fresh device can rebuild the
        /// inventory row without a catalog lookup.
        var tier: String
        var count: Int
        var dateObtained: Date?
    }
}

/// Errors surfaced by sync backends.
enum SyncError: LocalizedError {
    case notConfigured          // backend not wired up yet (SDK missing)
    case invalidUserID
    case message(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:  return "Sync isn't configured yet."
        case .invalidUserID:  return "Invalid user id for sync."
        case .message(let m): return m
        }
    }
}

/// The swappable seam for remote persistence (Supabase table today, your own
/// server later). Conflict resolution lives in `SyncController`, which
/// reconciles this with the local SwiftData store.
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

// The Supabase implementation lives in SupabaseSyncBackend.swift (real code
// behind `#if canImport(Supabase)`, a stub otherwise). The table schema is in
// docs/supabase.sql.
