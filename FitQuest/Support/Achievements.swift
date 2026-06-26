import Foundation
import SwiftUI

/// A snapshot of the player's stats used to evaluate achievement conditions.
struct ProgressSnapshot {
    var level: Int
    var totalPoints: Int
    var currentStreak: Int
    var longestStreak: Int
    var totalCompletions: Int
}

/// A unlockable badge. Definitions are static; unlocked state lives in
/// `UserProgress.unlockedAchievements`. Unlocking grants `bonusXP`.
struct Achievement: Identifiable {
    let id: String
    let title: String
    let detail: String
    let icon: String
    let color: Color
    let bonusXP: Int
    let isUnlocked: (ProgressSnapshot) -> Bool
}

enum AchievementCatalog {
    static let all: [Achievement] = [
        Achievement(id: "first_step", title: "First Step", detail: "Complete your first objective",
                    icon: "figure.walk", color: Sys.accent, bonusXP: 25) { $0.totalCompletions >= 1 },
        Achievement(id: "getting_started", title: "Warming Up", detail: "Complete 10 objectives",
                    icon: "figure.run", color: Sys.accent, bonusXP: 50) { $0.totalCompletions >= 10 },
        Achievement(id: "dedicated", title: "Dedicated", detail: "Complete 50 objectives",
                    icon: "dumbbell.fill", color: Sys.accent, bonusXP: 100) { $0.totalCompletions >= 50 },
        Achievement(id: "centurion", title: "Centurion", detail: "Complete 100 objectives",
                    icon: "shield.lefthalf.filled", color: Sys.gold, bonusXP: 200) { $0.totalCompletions >= 100 },
        Achievement(id: "on_fire", title: "On Fire", detail: "Reach a 3-day streak",
                    icon: "flame.fill", color: Sys.accent, bonusXP: 50) { $0.currentStreak >= 3 },
        Achievement(id: "week_warrior", title: "Week Warrior", detail: "Reach a 7-day streak",
                    icon: "flame.circle.fill", color: Sys.accentBright, bonusXP: 100) { $0.currentStreak >= 7 },
        Achievement(id: "unbreakable", title: "Unbreakable", detail: "Hit a 30-day best streak",
                    icon: "infinity.circle.fill", color: Sys.accentBright, bonusXP: 250) { $0.longestStreak >= 30 },
        Achievement(id: "rank_up", title: "Rank Up", detail: "Reach level 5",
                    icon: "arrow.up.circle.fill", color: Sys.accent, bonusXP: 75) { $0.level >= 5 },
        Achievement(id: "elite", title: "Elite Hunter", detail: "Reach level 10",
                    icon: "trophy.fill", color: Sys.gold, bonusXP: 200) { $0.level >= 10 },
        Achievement(id: "power_surge", title: "Power Surge", detail: "Earn 500 total EXP",
                    icon: "bolt.fill", color: Sys.danger, bonusXP: 150) { $0.totalPoints >= 500 },
    ]

    static func achievement(id: String) -> Achievement? { all.first { $0.id == id } }
}
