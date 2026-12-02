//
//  Workout.swift
//  WorkoutTracker
//
//  Created by Amal Sony on 6/16/26.
//

import Foundation
import SwiftData

@Model
final class Workout {
    var date: Date
    var name: String?
    var summary: String
    private var exerciseData: Data?
    
    init(date: Date = .now, name: String? = nil, summary: String) {
        self.date = date
        self.name = Self.cleanedName(name)
        self.summary = summary
    }

    convenience init(date: Date = .now, name: String? = nil, summary: String, exercises: [WorkoutExercise]) throws {
        self.init(date: date, name: name, summary: summary)
        exerciseData = try Self.encodeExercises(exercises)
    }

    static func log(date: Date = .now, name: String? = nil, summary: String, exercises: [WorkoutExercise], in context: ModelContext) throws {
        let workout = try Workout(date: date, name: name, summary: summary, exercises: exercises)
        context.insert(workout)
        do {
            try context.save()
        } catch {
            context.delete(workout)
            throw error
        }
    }

    var exercises: [WorkoutExercise] {
        guard let exerciseData else { return [] }
        return (try? JSONDecoder().decode([WorkoutExercise].self, from: exerciseData)) ?? []
    }

    func matchesSearch(_ query: String) -> Bool {
        name?.localizedStandardContains(query) == true || summary.localizedStandardContains(query) || exercises.contains { exercise in
            exercise.name.localizedStandardContains(query) || exercise.notes.localizedStandardContains(query)
        }
    }

    static func logged(on day: Date, calendar: Calendar) -> Predicate<Workout> {
        let interval = calendar.dateInterval(of: .day, for: day)
        let start = interval?.start ?? day
        let end = interval?.end ?? day
        return #Predicate { $0.date >= start && $0.date < end }
    }

    func saveEdits(date: Date, name: String?, summary: String, exercises: [WorkoutExercise], in context: ModelContext) throws {
        let updatedExerciseData = try Self.encodeExercises(exercises)
        let previousDate = self.date
        let previousName = self.name
        let previousSummary = self.summary
        let previousExerciseData = exerciseData

        self.date = date
        self.name = Self.cleanedName(name)
        self.summary = summary
        exerciseData = updatedExerciseData

        do {
            try context.save()
        } catch {
            self.date = previousDate
            self.name = previousName
            self.summary = previousSummary
            exerciseData = previousExerciseData
            throw error
        }
    }

    private static func cleanedName(_ name: String?) -> String? {
        guard let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    private static func encodeExercises(_ exercises: [WorkoutExercise]) throws -> Data? {
        guard !exercises.isEmpty else { return nil }
        return try JSONEncoder().encode(exercises)
    }
}
