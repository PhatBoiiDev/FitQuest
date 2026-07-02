import Foundation
import CryptoKit

/// What `SyncController` should do after comparing local and remote state.
enum SyncDecision: String, Equatable {
    /// Nothing changed on either side since the last sync.
    case upToDate
    /// Local is the winner — upload the local snapshot.
    case push
    /// Remote is the winner — write the remote snapshot into SwiftData.
    case apply
}

/// Pure last-write-wins reconciliation. Deliberately Foundation-only (no
/// SwiftData/SwiftUI) so it can be unit-checked outside the app target — see
/// scripts/SyncReconcilerTests.swift.
///
/// Inputs:
/// - `remoteUpdatedAt`: `updatedAt` of the fetched remote snapshot (nil = no row yet).
/// - `lastSyncedAt`: the remote `updatedAt` we recorded after our last successful
///   sync on this device (nil = this device has never synced this user).
/// - `localChanged`: whether the local snapshot's fingerprint differs from the
///   fingerprint recorded at the last successful sync.
/// - `localModifiedAt`: the first moment this device *noticed* the local change
///   (nil = unknown; treated as older than any remote write, so remote wins ties).
enum SyncReconciler {
    static func decide(remoteUpdatedAt: Date?,
                       lastSyncedAt: Date?,
                       localChanged: Bool,
                       localModifiedAt: Date?) -> SyncDecision {
        // No remote row yet: establish one (first device / fresh account).
        guard let remoteUpdatedAt else { return .push }

        // If we've never synced here, everything remote counts as new.
        let remoteChanged = lastSyncedAt.map { remoteUpdatedAt > $0 } ?? true

        switch (localChanged, remoteChanged) {
        case (false, false): return .upToDate
        case (true,  false): return .push
        case (false, true):  return .apply
        case (true,  true):
            // Both sides moved: last write wins. If we never observed when the
            // local change happened (e.g. first sync on a fresh install with an
            // existing account), the remote — whose timestamp we trust — wins.
            let localAt = localModifiedAt ?? .distantPast
            return localAt >= remoteUpdatedAt ? .push : .apply
        }
    }

    /// Stable content hash of a snapshot, ignoring `updatedAt` and inventory
    /// order, used to detect "did anything local actually change since the last
    /// sync" across launches.
    static func fingerprint(of snapshot: RemoteSnapshot) -> String {
        var normalized = snapshot
        normalized.updatedAt = Date(timeIntervalSince1970: 0)
        normalized.inventory.sort { $0.itemID < $1.itemID }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .secondsSince1970
        guard let data = try? encoder.encode(normalized) else { return "" }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
