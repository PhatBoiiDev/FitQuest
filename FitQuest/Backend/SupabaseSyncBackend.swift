import Foundation

// Supabase-backed player-state sync against the `player_state` table
// (schema + RLS policies: docs/supabase.sql — one jsonb row per user).
//
// The real implementation compiles automatically once the
// "supabase-community/supabase-swift" package is added to the target; until
// then the #else stub keeps the branch building. To go live in FitQuestApp:
//   SyncController(backend: SupabaseSyncBackend(url: ..., anonKey: ...))

#if canImport(Supabase)
import Supabase

struct SupabaseSyncBackend: SyncBackend {
    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    init(url: URL, anonKey: String) {
        self.init(client: SupabaseClient(supabaseURL: url, supabaseKey: anonKey))
    }

    /// Wire shape of a `player_state` row. The whole snapshot travels as one
    /// jsonb column; `updated_at` is mirrored into a real column so it can be
    /// indexed/inspected server-side.
    private struct Row: Codable {
        var user_id: UUID
        var snapshot: RemoteSnapshot
        var updated_at: Date
    }

    func fetch(userID: String) async throws -> RemoteSnapshot? {
        guard let uid = UUID(uuidString: userID) else { throw SyncError.invalidUserID }
        let rows: [Row] = try await client.from("player_state")
            .select()
            .eq("user_id", value: uid)
            .execute()
            .value
        guard let row = rows.first else { return nil }
        var snapshot = row.snapshot
        snapshot.updatedAt = row.updated_at   // the column is authoritative
        return snapshot
    }

    func save(_ snapshot: RemoteSnapshot, userID: String) async throws {
        guard let uid = UUID(uuidString: userID) else { throw SyncError.invalidUserID }
        let row = Row(user_id: uid, snapshot: snapshot, updated_at: snapshot.updatedAt)
        try await client.from("player_state")
            .upsert(row, onConflict: "user_id")
            .execute()
    }
}

#else

/// Stub so the branch compiles before the Supabase SDK is added. Fails loudly
/// if someone wires it up without the package present.
struct SupabaseSyncBackend: SyncBackend {
    let url: URL
    let anonKey: String

    func fetch(userID: String) async throws -> RemoteSnapshot? {
        throw SyncError.notConfigured
    }

    func save(_ snapshot: RemoteSnapshot, userID: String) async throws {
        throw SyncError.notConfigured
    }
}

#endif
