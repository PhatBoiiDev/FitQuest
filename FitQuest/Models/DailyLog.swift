import Foundation
import SwiftData

/// One record per calendar day capturing which exercises were completed and how
/// many points were earned. Drives history and streak calculations.
@Model
final class DailyLog {
    /// Normalized to the start of the day (see `DailyLog.normalize(_:)`).
    @Attribute(.unique) var date: Date
    /// IDs of `Exercise` templates completed on this day.
    var completedExerciseIDs: [UUID]
    var pointsEarned: Int
    /// Set once the daily quest completion reward (stat points) has been granted,
    /// so it can't be farmed by un/re-checking objectives.
    var questCompletionAwarded: Bool = false

    init(date: Date, completedExerciseIDs: [UUID] = [], pointsEarned: Int = 0) {
        self.date = DailyLog.normalize(date)
        self.completedExerciseIDs = completedExerciseIDs
        self.pointsEarned = pointsEarned
    }

    /// A day counts toward a streak once at least one exercise is completed.
    var isActive: Bool { !completedExerciseIDs.isEmpty }

    func isCompleted(_ exerciseID: UUID) -> Bool {
        completedExerciseIDs.contains(exerciseID)
    }

    /// Collapses any timestamp to midnight in the current calendar so each day
    /// maps to exactly one log.
    static func normalize(_ date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
    }
}
