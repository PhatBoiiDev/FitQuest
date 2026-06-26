import Foundation
import SwiftData

/// A named, user-defined routine (e.g. "Push Day", "Rest Day"). The Today screen
/// shows the objectives of whichever set is active (`UserProgress.activeSetID`).
@Model
final class ExerciseSet {
    @Attribute(.unique) var id: UUID
    var name: String
    var sortOrder: Int
    /// Exercises belonging to this set. Deleting the set deletes its exercises.
    @Relationship(deleteRule: .cascade, inverse: \Exercise.set)
    var exercises: [Exercise]

    init(id: UUID = UUID(), name: String, sortOrder: Int = 0, exercises: [Exercise] = []) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.exercises = exercises
    }

    /// Exercises in display order.
    var orderedExercises: [Exercise] {
        exercises.sorted { $0.sortOrder < $1.sortOrder }
    }
}
