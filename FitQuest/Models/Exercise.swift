import Foundation
import SwiftData

/// A single entry in the user's editable daily exercise list (a template,
/// not a per-day record). Completing it on a given day is tracked in `DailyLog`.
@Model
final class Exercise {
    /// Stable identifier referenced by `DailyLog.completedExerciseIDs`.
    @Attribute(.unique) var id: UUID
    var name: String
    var category: String
    var points: Int
    /// Target number of reps for this exercise (0 = no rep goal).
    var reps: Int = 0
    /// Position in the Today checklist; lower comes first.
    var sortOrder: Int
    /// The set this exercise belongs to (inverse of `ExerciseSet.exercises`).
    var set: ExerciseSet?

    init(
        id: UUID = UUID(),
        name: String,
        category: String = "General",
        points: Int = 10,
        reps: Int = 0,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.points = points
        self.reps = reps
        self.sortOrder = sortOrder
    }
}
