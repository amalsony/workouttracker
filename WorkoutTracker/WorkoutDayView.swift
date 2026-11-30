import SwiftData
import SwiftUI

struct WorkoutDayView: View {
    let day: Date
    @Query private var workouts: [Workout]

    init(day: Date, calendar: Calendar) {
        self.day = day
        _workouts = Query(
            filter: Workout.logged(on: day, calendar: calendar),
            sort: \Workout.date,
            order: .reverse
        )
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
                ContentUnavailableView("No Workouts That Day", systemImage: "calendar")
            }
        }
        .navigationTitle(day.formatted(date: .abbreviated, time: .omitted))
        .navigationBarTitleDisplayMode(.inline)
    }
}
