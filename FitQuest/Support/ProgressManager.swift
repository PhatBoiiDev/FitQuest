import Foundation
import SwiftData

/// Central place for the game rules: toggling an exercise for today, keeping
/// `UserProgress.totalPoints` in sync, and recomputing streaks from history.
/// Stateless — all state lives in SwiftData; pass in the `ModelContext`.
struct ProgressManager {
    let context: ModelContext

    // MARK: - Today's log

    /// Returns today's log, creating and inserting it if needed.
    func todayLog() -> DailyLog {
        let today = DailyLog.normalize(Date())
        let descriptor = FetchDescriptor<DailyLog>(
            predicate: #Predicate { $0.date == today }
        )
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let log = DailyLog(date: today)
        context.insert(log)
        return log
    }

    // MARK: - Mutations

    /// Toggles completion of `exercise` for today and rolls the point/streak
    /// totals forward. Returns the updated today log.
    @discardableResult
    func toggle(_ exercise: Exercise) -> DailyLog {
        let log = todayLog()
        // Streak EXP multiplier — fixed for the whole day (see StreakSystem),
        // so add/remove below stay symmetric no matter the toggle order.
        let multiplier = questMultiplier()

        if let idx = log.completedExerciseIDs.firstIndex(of: exercise.id) {
            log.completedExerciseIDs.remove(at: idx)
            adjustTotalPoints(by: -award(exercise.points, multiplier: multiplier))
        } else {
            log.completedExerciseIDs.append(exercise.id)
            adjustTotalPoints(by: award(exercise.points, multiplier: multiplier))
        }

        log.pointsEarned = recomputePoints(for: log, multiplier: multiplier)
        recomputeStreaks()
        // No synchronous save — SwiftData autosaves and MainShell saves on
        // backgrounding. Saving on every tap caused a disk-I/O frame hitch.
        return log
    }

    /// Streak-multiplied EXP for a base point value. Rounded per exercise so
    /// awarding and removing the same objective always cancel out exactly.
    private func award(_ points: Int, multiplier: Double) -> Int {
        Int((Double(points) * multiplier).rounded())
    }

    /// Recomputes a log's points from the current exercise list (used after the
    /// list or point values change), applying the streak multiplier per exercise.
    private func recomputePoints(for log: DailyLog, multiplier: Double = 1.0) -> Int {
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let pointsByID = Dictionary(uniqueKeysWithValues: exercises.map { ($0.id, $0.points) })
        return log.completedExerciseIDs.reduce(0) { $0 + award(pointsByID[$1] ?? 0, multiplier: multiplier) }
    }

    private func adjustTotalPoints(by delta: Int) {
        let progress = SeedData.ensureUserProgress(context)
        progress.totalPoints = max(0, progress.totalPoints + delta)
    }

    // MARK: - Achievements

    func snapshot() -> ProgressSnapshot {
        let progress = SeedData.ensureUserProgress(context)
        let logs = (try? context.fetch(FetchDescriptor<DailyLog>())) ?? []
        let completions = logs.reduce(0) { $0 + $1.completedExerciseIDs.count }
        return ProgressSnapshot(
            level: progress.level,
            totalPoints: progress.totalPoints,
            currentStreak: progress.currentStreak,
            longestStreak: progress.longestStreak,
            totalCompletions: completions
        )
    }

    /// Unlocks any newly-earned achievements, awards their bonus XP, and returns
    /// them (for celebrating). Loops because awarded XP can itself push the
    /// player past another achievement's threshold (e.g. "Power Surge").
    @discardableResult
    func evaluateAchievements() -> [Achievement] {
        let progress = SeedData.ensureUserProgress(context)
        var unlockedSet = Set(progress.unlockedAchievements)
        var newlyUnlocked: [Achievement] = []

        var changed = true
        while changed {
            changed = false
            let snap = snapshot()
            for achievement in AchievementCatalog.all
            where !unlockedSet.contains(achievement.id) && achievement.isUnlocked(snap) {
                unlockedSet.insert(achievement.id)
                newlyUnlocked.append(achievement)
                progress.totalPoints += achievement.bonusXP   // reward
                changed = true
            }
        }

        if !newlyUnlocked.isEmpty {
            progress.unlockedAchievements = AchievementCatalog.all
                .map(\.id).filter { unlockedSet.contains($0) }
        }
        return newlyUnlocked
    }

    // MARK: - Streaks

    /// Rebuilds current/longest streaks from all streak days. A day counts once
    /// it has at least one completed exercise — or was bridged by a Chrono
    /// Shard (streak freeze; see `StreakSystem`). The current streak counts
    /// consecutive streak days ending today (or yesterday, so it survives a day
    /// that's simply not finished yet).
    func recomputeStreaks() {
        let calendar = Calendar.current
        let activeDays = streakDays()

        // Longest run of consecutive active days, ever.
        var longest = 0
        let sorted = activeDays.sorted()
        var run = 0
        var previous: Date?
        for day in sorted {
            if let prev = previous, calendar.dateComponents([.day], from: prev, to: day).day == 1 {
                run += 1
            } else {
                run = 1
            }
            longest = max(longest, run)
            previous = day
        }

        // Current streak: anchor on today if active, else yesterday.
        let today = DailyLog.normalize(Date())
        var current = 0
        var cursor = today
        if !activeDays.contains(today) {
            cursor = calendar.date(byAdding: .day, value: -1, to: today)!
        }
        while activeDays.contains(cursor) {
            current += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor)!
        }

        let progress = SeedData.ensureUserProgress(context)
        progress.currentStreak = current
        progress.longestStreak = max(progress.longestStreak, longest)
    }
}
