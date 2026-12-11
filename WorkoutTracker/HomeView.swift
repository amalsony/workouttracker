//
//  HomeView.swift
//  WorkoutTracker
//
//  Created by Amal Sony on 6/18/26.
//

import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.calendar) private var calendar
    @AppStorage("userName") private var userName = ""
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text(greeting + (userName.isEmpty ? "" : (", " + userName)))
                        .font(.title2.bold())
                        .padding(.top, 8)

                    StreakCalendarView(workouts: workouts)
                    recentWorkouts
                }
                .padding()
                .padding(.bottom, 60)
            }
        }
    }

    private var recentWorkouts: some View {
        let now = Date.now
        let recent = workouts
            .drop(while: { calendar.compare($0.date, to: now, toGranularity: .day) == .orderedDescending })
            .prefix(3)

        return VStack(alignment: .leading, spacing: 12) {
            Text("Recent workouts")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                if recent.isEmpty {
                    Text("Log a workout to see it here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                } else {
                    ForEach(recent) { workout in
                        if workout.id != recent.first?.id {
                            Divider().padding(.horizontal)
                        }
                        NavigationLink {
                            WorkoutDetailView(workout: workout)
                        } label: {
                            HStack(spacing: 12) {
                                WorkoutHistoryRow(workout: workout)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.forward")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .accessibilityHidden(true)
                            }
                            .padding(.vertical, 12)
                            .padding(.horizontal)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .background(.secondary.opacity(0.08), in: .rect(cornerRadius: 16))
        }
    }

    private var greeting: String {
        switch calendar.component(.hour, from: .now) {
        case 5..<12:  "Good morning"
        case 12..<17: "Good afternoon"
        case 17..<22: "Good evening"
        default:      "Good night"
        }
    }
}
