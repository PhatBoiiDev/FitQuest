import Foundation
import SwiftData
import Observation

/// Orchestrates cloud sync: builds a `RemoteSnapshot` from SwiftData, reconciles
/// it against the remote row with last-write-wins, and applies whichever side
/// won. Views (future sync-status UI) read `isSyncing` / `lastSyncDate` /
/// `lastError`; app lifecycle calls `syncIfSignedIn`.
///
/// With `LocalSyncBackend` this whole class is a guaranteed no-op (`isEnabled`
/// is false), so shipping it wired-up changes nothing until a real backend is
/// swapped in.
@MainActor
@Observable
final class SyncController {
    // MARK: - Observable state (for future UI)

    private(set) var isSyncing = false
    private(set) var lastSyncDate: Date?
    private(set) var lastError: String?

    // MARK: - Wiring

    private let backend: SyncBackend
    private let defaults: UserDefaults

    /// True when a real (non-local) backend is wired in.
    var isEnabled: Bool { !(backend is LocalSyncBackend) }

    init(backend: SyncBackend, defaults: UserDefaults = .standard) {
        self.backend = backend
        self.defaults = defaults
    }

    // MARK: - Snapshot <-> SwiftData

    /// Assembles the syncable subset of the store into a wire DTO.
    /// `updatedAt` is stamped `now`; it only becomes meaningful when pushed.
    func buildSnapshot(context: ModelContext) -> RemoteSnapshot {
        let progress = SeedData.ensureUserProgress(context)
        let items = (try? context.fetch(FetchDescriptor<InventoryItem>())) ?? []
        return RemoteSnapshot(
            playerName: progress.playerName,
            totalPoints: progress.totalPoints,
            currentStreak: progress.currentStreak,
            longestStreak: progress.longestStreak,
            strength: progress.strength,
            vitality: progress.vitality,
            agility: progress.agility,
            intelligence: progress.intelligence,
            perception: progress.perception,
            availableStatPoints: progress.availableStatPoints,
            normalChests: progress.normalChests,
            specialChests: progress.specialChests,
            lastDailyChestDate: progress.lastDailyChestDate,
            unlockedAchievements: progress.unlockedAchievements,
            inventory: items
                .sorted { $0.itemID < $1.itemID }
                .map { .init(itemID: $0.itemID, tier: $0.tier,
                             count: $0.count, dateObtained: $0.dateObtained) },
            updatedAt: .now
        )
    }

    /// Writes a remote snapshot back into the models. Local-only fields
    /// (`activeSetID`, exercise sets, daily logs) are untouched; inventory is
    /// upserted by `itemID` — existing rows keep their local `dateObtained`,
    /// and local-only rows are never deleted (the game only accumulates items).
    func apply(_ snapshot: RemoteSnapshot, context: ModelContext) {
        let progress = SeedData.ensureUserProgress(context)
        progress.playerName = snapshot.playerName
        progress.totalPoints = snapshot.totalPoints
        progress.currentStreak = snapshot.currentStreak
        progress.longestStreak = snapshot.longestStreak
        progress.strength = snapshot.strength
        progress.vitality = snapshot.vitality
        progress.agility = snapshot.agility
        progress.intelligence = snapshot.intelligence
        progress.perception = snapshot.perception
        progress.availableStatPoints = snapshot.availableStatPoints
        progress.normalChests = snapshot.normalChests
        progress.specialChests = snapshot.specialChests
        progress.lastDailyChestDate = snapshot.lastDailyChestDate
        progress.unlockedAchievements = snapshot.unlockedAchievements

        let existing = (try? context.fetch(FetchDescriptor<InventoryItem>())) ?? []
        var byID = Dictionary(uniqueKeysWithValues: existing.map { ($0.itemID, $0) })
        for remote in snapshot.inventory {
            if let item = byID[remote.itemID] {
                item.count = remote.count
                item.tier = remote.tier
            } else {
                let item = InventoryItem(itemID: remote.itemID,
                                         tier: remote.tier,
                                         count: remote.count,
                                         dateObtained: remote.dateObtained ?? .now)
                context.insert(item)
                byID[remote.itemID] = item
            }
        }
    }

    // MARK: - Triggers

    /// Fire-and-forget entry point for app-lifecycle events. Guaranteed no-op
    /// unless a real backend is active AND a user is signed in.
    func syncIfSignedIn(_ auth: AuthController, container: ModelContainer) {
        guard isEnabled, let user = auth.currentUser else { return }
        Task { await sync(userID: user.id, context: container.mainContext) }
    }

    /// One full sync pass. Model access happens on the main actor (main
    /// context); the network work inside `backend.fetch`/`save` runs off it.
    func sync(userID: String, context: ModelContext) async {
        guard isEnabled, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        // 1. Snapshot local state and work out whether it changed since the
        //    last successful sync (content fingerprint, not timestamps).
        let local = buildSnapshot(context: context)
        let fingerprint = SyncReconciler.fingerprint(of: local)
        let syncedFingerprint = defaults.string(forKey: key(.fingerprint, userID))
        let localChanged = syncedFingerprint != fingerprint

        // Record the first moment we *noticed* the local change, so a later
        // conflict can compare it against the remote's updatedAt. Only after a
        // first successful sync — before that, remote should win conflicts.
        var localModifiedAt = defaults.object(forKey: key(.localModifiedAt, userID)) as? Date
        if localChanged, localModifiedAt == nil, syncedFingerprint != nil {
            localModifiedAt = .now
            defaults.set(localModifiedAt, forKey: key(.localModifiedAt, userID))
        }

        // 2. Fetch remote and let the reconciler pick a winner.
        do {
            let remote = try await backend.fetch(userID: userID)
            let lastSyncedAt = defaults.object(forKey: key(.lastSyncedAt, userID)) as? Date
            let decision = SyncReconciler.decide(remoteUpdatedAt: remote?.updatedAt,
                                                 lastSyncedAt: lastSyncedAt,
                                                 localChanged: localChanged,
                                                 localModifiedAt: localModifiedAt)
            switch decision {
            case .push:
                try await backend.save(local, userID: userID)
                recordSynced(at: local.updatedAt, fingerprint: fingerprint, userID: userID)

            case .apply:
                if let remote {
                    apply(remote, context: context)
                    try? context.save()   // rare, lifecycle-driven — not a hot path
                    // Re-fingerprint what's actually in the store now (local-only
                    // inventory rows survive apply), so the next pass sees "clean".
                    let applied = buildSnapshot(context: context)
                    recordSynced(at: remote.updatedAt,
                                 fingerprint: SyncReconciler.fingerprint(of: applied),
                                 userID: userID)
                }

            case .upToDate:
                break
            }
            lastSyncDate = .now
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - Sync bookkeeping (UserDefaults, per user)

    private enum MetaKey: String {
        case lastSyncedAt, localModifiedAt, fingerprint
    }

    private func key(_ meta: MetaKey, _ userID: String) -> String {
        "sync.\(meta.rawValue).\(userID)"
    }

    private func recordSynced(at date: Date, fingerprint: String, userID: String) {
        defaults.set(date, forKey: key(.lastSyncedAt, userID))
        defaults.set(fingerprint, forKey: key(.fingerprint, userID))
        defaults.removeObject(forKey: key(.localModifiedAt, userID))
    }
}
