import Foundation
import SwiftData

/// One logged food item: calories plus the five tracked macros (grams).
/// `day` is normalized to the start of its calendar day (same convention as
/// `DailyLog`) so each entry maps cleanly to one intake log.
///
/// Every property has a default so lightweight migration stays safe.
@Model
final class FoodEntry {
    @Attribute(.unique) var id: UUID = UUID()
    var name: String = ""
    /// kcal
    var calories: Double = 0
    /// grams
    var fats: Double = 0
    var carbs: Double = 0
    var sugar: Double = 0
    var protein: Double = 0
    var fiber: Double = 0
    /// Exact moment the entry was logged (drives in-day ordering).
    var timestamp: Date = Date()
    /// Start-of-day the entry counts toward (see `DailyLog.normalize(_:)`).
    var day: Date = DailyLog.normalize(Date())

    init(
        name: String,
        calories: Double = 0,
        fats: Double = 0,
        carbs: Double = 0,
        sugar: Double = 0,
        protein: Double = 0,
        fiber: Double = 0,
        timestamp: Date = Date(),
        day: Date? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.calories = calories
        self.fats = fats
        self.carbs = carbs
        self.sugar = sugar
        self.protein = protein
        self.fiber = fiber
        self.timestamp = timestamp
        self.day = DailyLog.normalize(day ?? timestamp)
    }
}
