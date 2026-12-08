import Foundation
import Testing
import Domain
@testable import FeatureWorkoutRun

@MainActor @Suite struct WorkoutSetupViewModelTests {
    private func hyrox() -> Workout {
        Workout(
            name: "WOD",
            format: .intervals,
            steps: [Step(type: .distance, movement: "Row", value: 250, unit: "m"), Step(type: .time, movement: "Repos", value: 60, unit: "s")],
            rounds: 4,
            followingParts: [
                WorkoutPart(title: "B", format: .forTime, steps: [Step(type: .reps, movement: "Wall Ball", value: 150, notes: "H/F : 120/110")], capTime: 900),
            ]
        )
    }

    @Test func rowsListEveryPart() {
        let model = WorkoutSetupViewModel(workout: hyrox())
        #expect(model.rows.map(\.title) == ["Partie 1 · Tours", "Partie 2 · Time cap"])
        #expect(model.rows.map(\.value) == ["4", "15:00"])
    }

    @Test func adjustsFirstPartRoundsAndLaterPartCap() {
        let model = WorkoutSetupViewModel(workout: hyrox())
        model.adjust(model.rows[0], by: 1)
        model.adjust(model.rows[1], by: -1)
        #expect(model.workout.rounds == 5)
        #expect(model.workout.followingParts[0].capTime == 840)
    }

    @Test func clampsValues() {
        let model = WorkoutSetupViewModel(workout: Workout(name: "A", format: .amrap, steps: [Step(type: .reps, movement: "Squat", value: 5)], capTime: 60))
        model.adjust(model.rows[0], by: -1)
        #expect(model.workout.capTime == 60)
    }

    @Test func exposesNotes() {
        let model = WorkoutSetupViewModel(workout: hyrox())
        #expect(model.note(part: 1, step: 0) == "H/F : 120/110")
        #expect(model.note(part: 0, step: 0) == nil)
    }

    @Test func emptyTitleBlocksStart() {
        let model = WorkoutSetupViewModel(workout: hyrox())
        model.rename("   ")
        #expect(model.readyWorkout == nil)
        model.rename("  Mon WOD ")
        #expect(model.readyWorkout?.name == "Mon WOD")
    }

    @Test func defaultCountdownIsTenSeconds() {
        #expect(WorkoutSetupViewModel(workout: hyrox()).countdown == 10)
    }
}
