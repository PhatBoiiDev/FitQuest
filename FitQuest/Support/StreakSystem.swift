import Foundation
import SwiftData

/// Streak-depth rules: the EXP multiplier tiers, one-time milestone rewards,
/// and the Chrono Shard streak-freeze. The tier thresholds are shared with
/// `StreakFlame`, so the flame visibly levels up exactly when the multiplier
/// does.
enum StreakSystem {

    // MARK: - Tiers & multiplier

    /// Streak day-counts at which the flame/multiplier tier increases.
    /// Tier 0: 0 days · 1: 1–2 · 2: 3–6 · 3: 7–13 · 4: 14–29 · 5: 30+.
    static let tierThresholds = [1, 3, 7, 14, 30]

    /// EXP multiplier per tier (index = tier). Capped at 1.5× from day 30 on.
    static let tierMultipliers: [Double] = [1.0, 1.0, 1.1, 1.25, 1.4, 1.5]

    /// Visual/multiplier tier 0...5 for a streak length.
    static func tier(for streak: Int) -> Int {
        tierThresholds.lastIndex { streak >= $0 }.map { $0 + 1 } ?? 0
    }

    /// The EXP multiplier a streak of `streak` days earns.
    static func multiplier(for streak: Int) -> Double {
        tierMultipliers[tier(for: streak)]
    }

    /// Compact label like "×1.25" (trailing zeros trimmed).
    static func multiplierLabel(_ multiplier: Double) -> String {
        var s = String(format: "%.2f", multiplier)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return "×\(s)"
    }

    // MARK: - Milestones

    struct Milestone: Identifiable {
        let days: Int
        let specialChests: Int
        let statPoints: Int
        let bonusXP: Int
        var id: Int { days }
    }

    /// One-time streak milestone rewards. Claimed day-counts persist in
    /// `UserProgress.claimedStreakMilestones`, so each fires exactly once —
    /// even if the streak later resets and climbs back.
    static let milestones: [Milestone] = [
        Milestone(days: 7,   specialChests: 1, statPoints: 0,  bonusXP: 50),
        Milestone(days: 14,  specialChests: 1, statPoints: 3,  bonusXP: 100),
        Milestone(days: 30,  specialChests: 2, statPoints: 5,  bonusXP: 200),
        Milestone(days: 60,  specialChests: 3, statPoints: 8,  bonusXP: 350),
        Milestone(days: 100, specialChests: 5, statPoints: 10, bonusXP: 500),
    ]

    // MARK: - Streak freeze

    /// Catalog id of the streak-freeze consumable (see `items.json`).
    static let freezeItemID = "chrono_shard"
    /// A shard only shatters for a streak worth preserving (>= this many days).
    static let freezeMinimumStreak = 3
}

// MARK: - ProgressManager: streak-depth mechanics

extension ProgressManager {

    // MARK: Multiplier

    /// The EXP multiplier in effect for today's quest. Based on the streak that
    /// today's training produces (run of streak days ending yesterday, plus
    /// today), so it is fixed for the whole day — toggling objectives on/off in
    /// any order awards and removes symmetric amounts.
    func questMultiplier() -> Double {
        StreakSystem.multiplier(for: streakCountingToday())
    }

    /// Consecutive streak days ending yesterday, plus one for today.
    func streakCountingToday() -> Int {
        let calendar = Calendar.current
        let days = streakDays()
        var count = 1
        var cursor = calendar.date(byAdding: .day, value: -1, to: DailyLog.normalize(Date()))!
        while days.contains(cursor) {
            count += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor)!
        }
        return count
    }

    /// Every day that counts toward a streak: days with at least one completed
    /// exercise, plus days bridged by a shattered Chrono Shard.
    func streakDays() -> Set<Date> {
        let logs = (try? context.fetch(FetchDescriptor<DailyLog>())) ?? []
        let progress = SeedData.ensureUserProgress(context)
        let frozen = progress.streakFreezeDates.map { DailyLog.normalize($0) }
        return Set(logs.filter { $0.isActive }.map(\.date)).union(frozen)
    }

    // MARK: Milestones

    /// Grants any newly-reached one-time streak milestones (chests, stat
    /// points, EXP) and returns them for celebrating.
    @discardableResult
    func evaluateStreakMilestones() -> [StreakSystem.Milestone] {
        let progress = SeedData.ensureUserProgress(context)
        let reached = StreakSystem.milestones.filter {
            progress.currentStreak >= $0.days
                && !progress.claimedStreakMilestones.contains($0.days)
        }
        for milestone in reached {
            progress.claimedStreakMilestones.append(milestone.days)
            progress.specialChests += milestone.specialChests
            progress.availableStatPoints += milestone.statPoints
            progress.totalPoints += milestone.bonusXP
        }
        return reached
    }

    // MARK: Streak freeze (day-rollover guard)

    struct StreakFreezeEvent {
        /// The streak length as preserved (including the frozen day).
        let preservedStreak: Int
        let shardsRemaining: Int
    }

    /// Runs the day-rollover check; call on app open / return to foreground.
    ///
    /// Rule: if exactly ONE calendar day was missed since the last streak day,
    /// the run being preserved is at least `freezeMinimumStreak` days, and the
    /// Player holds a Chrono Shard, one shard is consumed and the missed day is
    /// recorded as frozen (it then counts as a streak day). Gaps of two or more
    /// missed days break the streak and consume nothing. Idempotent: once a day
    /// is frozen it joins the streak set, so reopening finds no gap. Device
    /// dates moved backwards produce a non-positive gap and are ignored.
    func evaluateStreakProtection() -> StreakFreezeEvent? {
        defer { recomputeStreaks() }   // keep streak numbers fresh either way

        let calendar = Calendar.current
        let today = DailyLog.normalize(Date())
        let days = streakDays().filter { $0 < today }
        guard let last = days.max() else { return nil }
        let missed = (calendar.dateComponents([.day], from: last, to: today).day ?? 0) - 1
        guard missed == 1 else { return nil }

        // Length of the run ending at the last streak day.
        var run = 0
        var cursor = last
        while days.contains(cursor) {
            run += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor)!
        }
        guard run >= StreakSystem.freezeMinimumStreak else { return nil }
        guard let remaining = consumeFreezeItem() else { return nil }

        let progress = SeedData.ensureUserProgress(context)
        progress.streakFreezeDates.append(calendar.date(byAdding: .day, value: 1, to: last)!)
        return StreakFreezeEvent(preservedStreak: run + 1, shardsRemaining: remaining)
    }

    /// Consumes one streak-freeze item. Returns the remaining count, or nil if
    /// none are held.
    private func consumeFreezeItem() -> Int? {
        let id = StreakSystem.freezeItemID
        let descriptor = FetchDescriptor<InventoryItem>(predicate: #Predicate { $0.itemID == id })
        guard let entry = try? context.fetch(descriptor).first, entry.count > 0 else { return nil }
        entry.count -= 1
        let remaining = entry.count
        if remaining == 0 { context.delete(entry) }
        return remaining
    }
}
