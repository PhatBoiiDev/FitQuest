// Standalone assertions for the sync reconciliation logic.
// (The project has no unit-test target yet; this compiles the two pure
// Foundation sources straight from the app and checks them on macOS.)
//
// Run from the repo root:
//   swiftc -o /tmp/fitquest-sync-tests \
//     FitQuest/Backend/SyncService.swift \
//     FitQuest/Backend/SyncReconciler.swift \
//     scripts/SyncReconcilerTests.swift \
//   && /tmp/fitquest-sync-tests

import Foundation

@main
struct SyncReconcilerTests {
    static var failures = 0

    static func expect(_ actual: SyncDecision, _ expected: SyncDecision,
                       _ name: String) {
        if actual == expected {
            print("PASS  \(name)")
        } else {
            failures += 1
            print("FAIL  \(name): expected .\(expected.rawValue), got .\(actual.rawValue)")
        }
    }

    static func check(_ condition: Bool, _ name: String) {
        if condition {
            print("PASS  \(name)")
        } else {
            failures += 1
            print("FAIL  \(name)")
        }
    }

    static func snapshot(points: Int = 100,
                         inventory: [RemoteSnapshot.RemoteItem] = [],
                         updatedAt: Date = .now) -> RemoteSnapshot {
        RemoteSnapshot(
            playerName: "Jin-Woo", totalPoints: points,
            currentStreak: 3, longestStreak: 9,
            strength: 5, vitality: 4, agility: 3, intelligence: 2, perception: 1,
            availableStatPoints: 2, normalChests: 1, specialChests: 0,
            lastDailyChestDate: Date(timeIntervalSince1970: 1_700_000_000),
            unlockedAchievements: ["first_blood"],
            inventory: inventory, updatedAt: updatedAt
        )
    }

    static func main() {
        let t0 = Date(timeIntervalSince1970: 1_000)
        let t1 = Date(timeIntervalSince1970: 2_000)
        let t2 = Date(timeIntervalSince1970: 3_000)

        // --- decide() ---

        expect(SyncReconciler.decide(remoteUpdatedAt: nil, lastSyncedAt: nil,
                                     localChanged: false, localModifiedAt: nil),
               .push, "no remote row -> push (establish)")

        expect(SyncReconciler.decide(remoteUpdatedAt: nil, lastSyncedAt: nil,
                                     localChanged: true, localModifiedAt: nil),
               .push, "no remote row + local progress -> push")

        expect(SyncReconciler.decide(remoteUpdatedAt: t1, lastSyncedAt: t1,
                                     localChanged: false, localModifiedAt: nil),
               .upToDate, "nothing changed -> upToDate")

        expect(SyncReconciler.decide(remoteUpdatedAt: t1, lastSyncedAt: t1,
                                     localChanged: true, localModifiedAt: t2),
               .push, "only local changed -> push")

        expect(SyncReconciler.decide(remoteUpdatedAt: t2, lastSyncedAt: t1,
                                     localChanged: false, localModifiedAt: nil),
               .apply, "only remote changed -> apply")

        expect(SyncReconciler.decide(remoteUpdatedAt: t1, lastSyncedAt: t0,
                                     localChanged: true, localModifiedAt: t2),
               .push, "conflict, local newer -> push (LWW)")

        expect(SyncReconciler.decide(remoteUpdatedAt: t2, lastSyncedAt: t0,
                                     localChanged: true, localModifiedAt: t1),
               .apply, "conflict, remote newer -> apply (LWW)")

        expect(SyncReconciler.decide(remoteUpdatedAt: t1, lastSyncedAt: t0,
                                     localChanged: true, localModifiedAt: t1),
               .push, "conflict, exact tie -> push (local wins ties)")

        expect(SyncReconciler.decide(remoteUpdatedAt: t1, lastSyncedAt: nil,
                                     localChanged: true, localModifiedAt: nil),
               .apply, "first sync on device, remote exists -> remote wins")

        // --- fingerprint() ---

        let sword = RemoteSnapshot.RemoteItem(itemID: "sword", tier: "B",
                                              count: 1, dateObtained: t0)
        let potion = RemoteSnapshot.RemoteItem(itemID: "potion", tier: "E",
                                               count: 3, dateObtained: t1)

        check(SyncReconciler.fingerprint(of: snapshot(updatedAt: t0))
                == SyncReconciler.fingerprint(of: snapshot(updatedAt: t2)),
              "fingerprint ignores updatedAt")

        check(SyncReconciler.fingerprint(of: snapshot(inventory: [sword, potion]))
                == SyncReconciler.fingerprint(of: snapshot(inventory: [potion, sword])),
              "fingerprint ignores inventory order")

        check(SyncReconciler.fingerprint(of: snapshot(points: 100))
                != SyncReconciler.fingerprint(of: snapshot(points: 101)),
              "fingerprint detects content change")

        check(!SyncReconciler.fingerprint(of: snapshot()).isEmpty,
              "fingerprint is non-empty")

        // --- verdict ---
        if failures > 0 {
            print("\n\(failures) FAILURE(S)")
            exit(1)
        }
        print("\nAll sync reconciliation tests passed.")
    }
}
