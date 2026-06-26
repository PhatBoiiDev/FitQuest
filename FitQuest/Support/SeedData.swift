import Foundation
import SwiftData

/// Creates the starter content on first launch: a default exercise list and a
/// fresh `UserProgress`. Safe to call on every launch — it no-ops if data exists.
enum SeedData {
    static let defaultExercises: [(name: String, category: String, points: Int)] = [
        ("Push-ups",        "Strength",   10),
        ("Sit-ups",         "Core",       10),
        ("Squats",          "Strength",   10),
        ("Plank (1 min)",   "Core",       15),
        ("Run (1 mile)",    "Cardio",     25),
        ("Stretch",         "Mobility",    5),
    ]

    static let defaultSetName = "Daily Routine"

    static func bootstrap(_ context: ModelContext) {
        seedExercisesIfNeeded(context)
        ensureUserProgress(context)
        ensureActiveSet(context)
        try? context.save()
    }

    /// Guarantees there is at least one set, every exercise belongs to a set, and
    /// `activeSetID` points at a real set.
    @discardableResult
    static func ensureActiveSet(_ context: ModelContext) -> ExerciseSet {
        let sets = (try? context.fetch(FetchDescriptor<ExerciseSet>())) ?? []
        let progress = ensureUserProgress(context)

        // Create the default set if none exist, adopting any orphan exercises.
        let defaultSet: ExerciseSet
        if let first = sets.sorted(by: { $0.sortOrder < $1.sortOrder }).first {
            defaultSet = first
        } else {
            defaultSet = ExerciseSet(name: defaultSetName, sortOrder: 0)
            context.insert(defaultSet)
        }

        let allExercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        for exercise in allExercises where exercise.set == nil {
            exercise.set = defaultSet
        }

        // Ensure the active pointer is valid.
        let setIDs = Set(((try? context.fetch(FetchDescriptor<ExerciseSet>())) ?? []).map(\.id))
        if progress.activeSetID == nil || !setIDs.contains(progress.activeSetID!) {
            progress.activeSetID = defaultSet.id
        }
        return defaultSet
    }

    /// The currently active set (falls back to creating/choosing one).
    static func activeSet(_ context: ModelContext) -> ExerciseSet? {
        let progress = ensureUserProgress(context)
        let sets = (try? context.fetch(FetchDescriptor<ExerciseSet>())) ?? []
        if let id = progress.activeSetID, let match = sets.first(where: { $0.id == id }) {
            return match
        }
        return ensureActiveSet(context)
    }

    private static func seedExercisesIfNeeded(_ context: ModelContext) {
        let existing = try? context.fetchCount(FetchDescriptor<Exercise>())
        guard (existing ?? 0) == 0 else { return }

        for (index, item) in defaultExercises.enumerated() {
            context.insert(
                Exercise(
                    name: item.name,
                    category: item.category,
                    points: item.points,
                    sortOrder: index
                )
            )
        }
    }

    @discardableResult
    static func ensureUserProgress(_ context: ModelContext) -> UserProgress {
        if let existing = try? context.fetch(FetchDescriptor<UserProgress>()).first {
            return existing
        }
        let progress = UserProgress()
        context.insert(progress)
        return progress
    }
}
