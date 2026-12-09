import SwiftData
import SwiftUI

struct WorkoutDayView: View {
    let day: Date
    private let calendar: Calendar
    @Query private var workouts: [Workout]
    @State private var showingLogSheet = false

    init(day: Date, calendar: Calendar) {
        self.day = day
        self.calendar = calendar
        _workouts = Query(
            filter: Workout.logged(on: day, calendar: calendar),
            sort: \Workout.date,
            order: .reverse
        )
    }

    private var canLogWorkout: Bool {
        calendar.compare(day, to: .now, toGranularity: .day) != .orderedDescending
    }

    var body: some View {
        List(workouts) { workout in
            NavigationLink {
                WorkoutDetailView(workout: workout)
            } label: {
                WorkoutHistoryRow(workout: workout, dateStyle: .time)
            }
        }
        .overlay {
            if workouts.isEmpty {
                ContentUnavailableView {
                    Label("No Workouts That Day", systemImage: "calendar")
                } actions: {
                    if canLogWorkout {
                        Button("Log Workout") { showingLogSheet = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
        }
        .navigationTitle(day.formatted(date: .abbreviated, time: .omitted))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if canLogWorkout && !workouts.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Log Workout", systemImage: "plus") { showingLogSheet = true }
                }
            }
        }
        .sheet(isPresented: $showingLogSheet) {
            LogWorkoutView(initialDate: calendar.isDateInToday(day) ? nil : day)
                .presentationDetents([.medium, .large])
        }
    }
}
