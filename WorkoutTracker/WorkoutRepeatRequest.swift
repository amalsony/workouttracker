import Foundation
import SwiftData

struct WorkoutRepeatRequest {
    let workoutName: String

    struct Draft {
        let name: String
        let exercises: [WorkoutExercise]
    }

    struct Source: Identifiable {
        let id: PersistentIdentifier
        let name: String
        let date: Date
        let exercises: [WorkoutExercise]

        func makeDraft() -> Draft {
            Draft(name: name, exercises: exercises.map { exercise in
                var copy = exercise
                copy.id = UUID()
                for index in copy.setEntries.indices {
                    copy.setEntries[index].id = UUID()
                }
                return copy
            })
        }
    }

    struct Selection {
        let sources: [Source]
        private(set) var source: Source
        private var drafts: [Source.ID: Draft] = [:]

        init?(sources: [Source]) {
            guard let latest = sources.first else { return nil }
            self.sources = sources
            source = latest
        }

        mutating func select(_ id: Source.ID, keeping draft: Draft) -> Draft? {
            guard id != source.id, let next = sources.first(where: { $0.id == id }) else { return nil }
            drafts[source.id] = draft
            source = next
            return drafts[id] ?? next.makeDraft()
        }
    }

    enum RepeatError: LocalizedError {
        case missingName
        case noMatch(String)

        var errorDescription: String? {
            switch self {
            case .missingName:
                return "Try naming the workout, for example: “Repeat my Push Day sets from last week.”"
            case .noMatch(let name):
                return "No saved workout with exercises matched “\(name)” last week."
            }
        }
    }

    static func directRequest(in transcript: String) -> Self? {
        let pattern = #/(?i)^(?:(?:please|can you|could you|would you)\s+)*(?:repeat|redo|copy|reuse|use)\s+(?:my\s+|the\s+)?(.+?)(?:\s+(?:workout\s+)?sets?|\s+workout)?(?:,?\s+from)?\s+(?:last|the previous)\s+week(?:\s+please)?[.!?…\s]*$/#
        guard let match = transcript.wholeMatch(of: pattern) else { return nil }
        return request(named: String(match.output.1), in: transcript)
    }

    static func looksLikeRequest(_ transcript: String) -> Bool {
        guard transcript.contains(#/(?i)\b(?:last|previous)\s+week\b/#) else { return false }
        return transcript.contains(#/(?i)\b(?:repeat(?:ed)?|redo|copy|reuse)\b/#)
            || transcript.contains(#/(?i)\b(?:same|again)\b/#)
            || transcript.contains(#/(?i)^(?:(?:please|can you|could you|would you)\s+)*use\b/#)
    }

    static func request(named name: String, in transcript: String) -> Self? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        guard containsName(name, in: transcript) else { return nil }
        return Self(workoutName: name)
    }

    func load(in context: ModelContext, now: Date = .now, calendar: Calendar) throws -> Selection {
        guard let current = calendar.dateInterval(of: .weekOfYear, for: now),
              let previous = calendar.dateInterval(of: .weekOfYear, for: current.start.addingTimeInterval(-1)) else {
            throw RepeatError.noMatch(workoutName)
        }

        let start = previous.start
        let end = previous.end
        let descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate { $0.date >= start && $0.date < end },
            sortBy: [SortDescriptor(\Workout.date, order: .reverse)]
        )

        let sources: [Source] = try context.fetch(descriptor).compactMap { workout in
            let exercises = workout.exercises
            guard !exercises.isEmpty, matches(workout, exercises: exercises) else { return nil }
            return Source(
                id: workout.persistentModelID,
                name: workout.name ?? workoutName,
                date: workout.date,
                exercises: exercises
            )
        }
        guard let selection = Selection(sources: sources) else { throw RepeatError.noMatch(workoutName) }
        return selection
    }

    private func matches(_ workout: Workout, exercises: [WorkoutExercise]) -> Bool {
        if let name = workout.name {
            return Self.containsName(workoutName, in: name)
        }
        return exercises.contains { Self.containsName(workoutName, in: $0.name) }
            || Self.containsName(workoutName, in: exercises.map(\.name).formatted(.list(type: .and)))
            || Self.containsName(workoutName, in: workout.summary)
    }

    private static func containsName(_ name: String, in text: String) -> Bool {
        let queryWords = words(in: name)
        guard !queryWords.isEmpty else { return false }
        return " \(words(in: text)) ".contains(" \(queryWords) ")
    }

    private static func words(in value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .split { !$0.isLetter && !$0.isNumber }
            .joined(separator: " ")
    }
}
