//
//  WorkoutsView.swift
//  WorkoutTracker
//
//  Created by Amal Sony on 6/16/26.
//

import SwiftUI
import SwiftData

struct WorkoutsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]
    @State private var showingLogSheet = false
    @State private var searchText = ""

    var body: some View {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let visibleWorkouts = query.isEmpty ? workouts : workouts.filter { $0.matchesSearch(query) }

        NavigationStack {
            List {
                ForEach(visibleWorkouts) { workout in
                    NavigationLink {
                        WorkoutDetailView(workout: workout)
                    } label: {
                        WorkoutHistoryRow(workout: workout)
                    }
                }
                .onDelete { offsets in
                    for index in offsets {
                        context.delete(visibleWorkouts[index])
                    }
                }
            }
            .navigationTitle("Workouts")
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search workouts"
            )
            .overlay {
                if workouts.isEmpty {
                    ContentUnavailableView(
                        "No Workouts Yet",
                        systemImage: "figure.run",
                        description: Text("Tap + to log your first workout.")
                    )
                } else if visibleWorkouts.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingLogSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Log a workout")
                }
            }
        }
        .sheet(isPresented: $showingLogSheet) {
            LogWorkoutView()
                .presentationDetents([.medium, .large])
        }
    }
}

struct WorkoutHistoryRow: View {
    let workout: Workout
    var dateStyle: Text.DateStyle = .date

    var body: some View {
        let names = workout.exercises.map(\.name)
        VStack(alignment: .leading, spacing: 4) {
            Text(workout.name ?? (names.isEmpty ? workout.summary : names.formatted(.list(type: .and))))
                .font(.headline)
                .lineLimit(2)
            Text(workout.date, style: dateStyle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    WorkoutsView()
        .modelContainer(for: Workout.self, inMemory: true)
}
