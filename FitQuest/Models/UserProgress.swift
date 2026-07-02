import Foundation
import SwiftData

/// Singleton-style aggregate of the player's lifetime progress. Exactly one
/// instance is expected in the store (created on first launch).
@Model
final class UserProgress {
    var totalPoints: Int
    var currentStreak: Int
    var longestStreak: Int
    /// IDs of achievements the player has unlocked (see `Achievement`).
    var unlockedAchievements: [String]
    /// The currently selected exercise set shown on the Today screen.
    var activeSetID: UUID?
    /// The player's chosen name (set during onboarding).
    var playerName: String = ""

    // MARK: - RPG stats (manually allocated from earned stat points)
    var strength: Int = 0
    var vitality: Int = 0
    var agility: Int = 0
    var intelligence: Int = 0
    var perception: Int = 0
    /// Unspent stat points available to allocate.
    var availableStatPoints: Int = 0

    // MARK: - Chests (unopened)
    var normalChests: Int = 0
    var specialChests: Int = 0
    /// Last calendar day a daily-login normal chest was granted.
    var lastDailyChestDate: Date?

    // MARK: - Streak depth (defaults required for lightweight migration)
    /// Calendar days (normalized) that were bridged by a shattered Chrono Shard
    /// (streak freeze). These count as streak days when recomputing streaks.
    var streakFreezeDates: [Date] = []
    /// Streak milestone day-counts already claimed — each is one-time, forever.
    var claimedStreakMilestones: [Int] = []

    init(totalPoints: Int = 0, currentStreak: Int = 0, longestStreak: Int = 0,
         unlockedAchievements: [String] = [], activeSetID: UUID? = nil, playerName: String = "") {
        self.totalPoints = totalPoints
        self.currentStreak = currentStreak
        self.longestStreak = longestStreak
        self.unlockedAchievements = unlockedAchievements
        self.activeSetID = activeSetID
        self.playerName = playerName
    }

    // MARK: - Stat balance

    /// Stat points granted per level gained.
    static let statPointsPerLevel = 3
    /// Stat points granted for completing the daily quest.
    static let statPointsPerQuest = 2

    // MARK: - Leveling (linear: 100 points per level, MVP)

    static let pointsPerLevel = 100

    var level: Int { totalPoints / Self.pointsPerLevel + 1 }

    var pointsIntoCurrentLevel: Int { totalPoints % Self.pointsPerLevel }

    var pointsForNextLevel: Int { Self.pointsPerLevel }

    /// 0...1 progress toward the next level, for progress bars.
    var levelProgress: Double {
        Double(pointsIntoCurrentLevel) / Double(pointsForNextLevel)
    }
}
