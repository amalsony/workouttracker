//
//  ContentView.swift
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

    var body: some View {
        NavigationStack {
            List {
                ForEach(workouts) { workout in
                    NavigationLink {
                        WorkoutDetailView(workout: workout)
                    } label: {
                        WorkoutHistoryRow(workout: workout)
                    }
                }
                .onDelete(perform: deleteWorkouts)
            }
            .navigationTitle("Workouts")
            .overlay {
                if workouts.isEmpty {
                    ContentUnavailableView(
                        "No Workouts Yet",
                        systemImage: "figure.run",
                        description: Text("Tap + to log your first workout.")
                    )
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

    private func deleteWorkouts(at offsets: IndexSet) {
        for index in offsets {
            context.delete(workouts[index])
        }
    }
}

struct WorkoutHistoryRow: View {
    let workout: Workout
    var dateStyle: Text.DateStyle = .date

    var body: some View {
        let names = workout.exercises.map(\.name)
        VStack(alignment: .leading, spacing: 4) {
            Text(names.isEmpty ? workout.summary : names.formatted(.list(type: .and)))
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
