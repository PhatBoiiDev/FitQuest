import Foundation
import SwiftData

/// In-memory container with seeded data for SwiftUI previews.
enum PreviewData {
    @MainActor static let container: ModelContainer = {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(
            for: Exercise.self, ExerciseSet.self, DailyLog.self, UserProgress.self, InventoryItem.self, FoodEntry.self,
            configurations: config
        )
        let context = container.mainContext

        SeedData.bootstrap(context)

        // Give the preview some progress to look at.
        let progress = SeedData.ensureUserProgress(context)
        progress.totalPoints = 240
        progress.currentStreak = 3
        progress.longestStreak = 7
        try? context.save()

        return container
    }()
}
