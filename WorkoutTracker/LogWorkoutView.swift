//
//  LogWorkoutView.swift
//  WorkoutTracker
//
//  Created by Amal Sony on 6/19/26.
//

import SwiftUI
import SwiftData

struct LogWorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.calendar) private var calendar
    @State private var transcriber = SpeechTranscriberService()
    @State private var speechTask: Task<Void, Never>?
    @State private var speechProgress = "Preparing microphone…"
    @State private var parseTask: Task<Void, Never>?
    @State private var parseError: String?
    @State private var selectedWorkoutDate: Date?
    @State private var exercises: [WorkoutExercise] = []
    @State private var draftName = ""
    @State private var repeatSelection: WorkoutRepeatRequest.Selection?
    @State private var repeatNotes = ""
    @State private var reviewedNotes: String?
    @State private var isManualDraft = false
    @State private var showingReview = false
    @State private var showingSaveError = false
    @State private var isSaving = false

    init(initialDate: Date? = nil) {
        _selectedWorkoutDate = State(initialValue: initialDate)
    }

    private var notes: String {
        transcriber.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isBusy: Bool {
        speechTask != nil || transcriber.isRecording || parseTask != nil || isSaving
    }

    private var canReview: Bool {
        !notes.isEmpty && !isBusy
    }

    private var workoutDate: Binding<Date> {
        Binding(
            get: { selectedWorkoutDate ?? .now },
            set: { selectedWorkoutDate = $0 }
        )
    }

    var body: some View {
        NavigationStack {
            Group {
                if showingReview {
                    WorkoutReviewView(
                        notes: notes,
                        repeatSelection: repeatSelection,
                        workoutDate: workoutDate,
                        name: $draftName,
                        repeatNotes: $repeatNotes,
                        exercises: $exercises,
                        repeatSourceID: Binding(
                            get: { repeatSelection?.source.id },
                            set: { if let id = $0 { selectRepeatSource(id) } }
                        )
                    )
                } else {
                    captureForm
                }
            }
            .navigationTitle(showingReview ? "Review Workout" : "Log a Workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if showingReview {
                        Button("Back") { showingReview = false }
                    } else {
                        Button("Cancel") {
                            cancelTasks()
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if showingReview {
                        Button("Save") { saveWorkout(exercises: exercises) }
                            .disabled(isSaving || exercises.isEmpty || !exercises.allSatisfy(\.isValid))
                    } else {
                        Button("Review", action: parseWorkout)
                            .disabled(!canReview)
                    }
                }
            }
            .alert("Couldn’t save workout", isPresented: $showingSaveError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Your changes are still here. You can try saving again.")
            }
        }
        .onDisappear(perform: cancelTasks)
    }

    private var captureForm: some View {
        @Bindable var transcriber = transcriber

        return Form {
            Section {
                TextField(
                    "e.g. Squats: 10 reps at 40 kg, then 8 reps at 50 kg",
                    text: $transcriber.transcript,
                    axis: .vertical
                )
                .accessibilityLabel("Workout notes")
                .lineLimit(3...7)
                .disabled(transcriber.isRecording || speechTask != nil || parseTask != nil)
            } header: {
                Text("Workout notes")
            } footer: {
                Text("Describe what you did or say “Repeat my Push Day sets from last week,” then tap Review.")
            }

            Section {
                Button(action: toggleRecording) {
                    if transcriber.isRecording {
                        Label("Stop recording", systemImage: "stop.circle.fill")
                            .foregroundStyle(.red)
                    } else {
                        Label(notes.isEmpty ? "Record workout" : "Add voice notes", systemImage: "mic")
                    }
                }
                .disabled(speechTask != nil || parseTask != nil)

                if speechTask != nil {
                    ProgressView(speechProgress)
                } else if transcriber.isRecording {
                    Label("Listening…", systemImage: "waveform")
                        .foregroundStyle(.secondary)
                }

                if let error = transcriber.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if parseTask != nil {
                Section {
                    ProgressView("Preparing workout…")
                }
            }
            if let parseError {
                Section {
                    Text(parseError)
                        .foregroundStyle(.secondary)
                }
            }
            Section {
                DatePicker("Workout date", selection: workoutDate, in: ...Date.now, displayedComponents: .date)
                    .disabled(isBusy)
                Button("Log Manually", action: openManualReview)
                    .disabled(isBusy)
                if !notes.isEmpty {
                    Button("Save as Note") { saveWorkout(exercises: []) }
                        .disabled(!canReview)
                }
            }
        }
    }

    private func openManualReview() {
        guard !isBusy else { return }
        if reviewedNotes != notes {
            if repeatSelection != nil {
                clearRepeatDraft()
                exercises = []
            }
            if exercises.isEmpty { exercises = [WorkoutExercise()] }
            reviewedNotes = notes
            isManualDraft = true
        }
        showingReview = true
    }

    private func toggleRecording() {
        guard speechTask == nil, parseTask == nil else { return }
        let isFinishing = transcriber.isRecording
        speechProgress = isFinishing ? "Finishing transcript…" : "Preparing microphone…"
        parseError = nil
        speechTask = Task {
            defer { speechTask = nil }
            if isFinishing {
                await transcriber.finishRecording()
            } else {
                await transcriber.start()
            }
        }
    }

    private func parseWorkout() {
        guard canReview else { return }
        let source = notes
        parseError = nil
        if source == reviewedNotes && !isManualDraft {
            showingReview = true
            return
        }
        parseTask = Task {
            defer { parseTask = nil }
            do {
                let parser = WorkoutParser()
                let request = try await parser.repeatRequest(in: source)
                try Task.checkCancellation()
                if let request {
                    let selection = try request.load(in: context, calendar: calendar)
                    repeatSelection = selection
                    repeatNotes = ""
                    applyRepeatDraft(selection.source.makeDraft())
                } else {
                    let result = try await parser.parse(source)
                    try Task.checkCancellation()
                    if repeatSelection != nil { clearRepeatDraft() }
                    exercises = result
                }
                reviewedNotes = source
                isManualDraft = false
                showingReview = true
            } catch let error as WorkoutParser.ParseError {
                if !Task.isCancelled { parseError = error.localizedDescription }
            } catch let error as WorkoutRepeatRequest.RepeatError {
                if !Task.isCancelled { parseError = error.localizedDescription }
            } catch {
                if !Task.isCancelled {
                    parseError = "Couldn’t extract workout details. Try shorter notes or save them as a note."
                }
            }
        }
    }

    private func selectRepeatSource(_ id: WorkoutRepeatRequest.Source.ID) {
        let current = WorkoutRepeatRequest.Draft(name: draftName, exercises: exercises)
        if let draft = repeatSelection?.select(id, keeping: current) {
            applyRepeatDraft(draft)
        }
    }

    private func applyRepeatDraft(_ draft: WorkoutRepeatRequest.Draft) {
        draftName = draft.name
        exercises = draft.exercises
    }

    private func clearRepeatDraft() {
        draftName = ""
        repeatSelection = nil
        repeatNotes = ""
    }

    private func cancelTasks() {
        parseTask?.cancel()
        speechTask?.cancel()
        transcriber.stop()
    }

    private func saveWorkout(exercises: [WorkoutExercise]) {
        let summary = showingReview && repeatSelection != nil
            ? repeatNotes.trimmingCharacters(in: .whitespacesAndNewlines)
            : notes
        guard !isBusy, !exercises.isEmpty || !summary.isEmpty, exercises.allSatisfy(\.isValid) else { return }
        isSaving = true

        do {
            try Workout.log(
                date: selectedWorkoutDate ?? .now,
                name: showingReview ? draftName : nil,
                summary: summary,
                exercises: exercises.map(\.cleanedUp),
                in: context
            )
            dismiss()
        } catch {
            isSaving = false
            showingSaveError = true
        }
    }
}
