import Foundation
import Testing
import Domain
import TestSupport
@testable import FeatureWorkoutRun

@MainActor @Suite struct MultiPartRunViewModelTests {
    private final class Box { var records: [SessionRecord] = [] }

    private func makeWorkout() -> Workout {
        Workout(
            name: "You go, I go",
            format: .amrap,
            steps: [Step(type: .reps, movement: "Bike", value: 10, unit: "cal")],
            capTime: 60,
            followingParts: [
                .rest(seconds: 30),
                WorkoutPart(title: "AMRAP 2", format: .amrap, steps: [Step(type: .reps, movement: "Row", value: 10, unit: "cal")], capTime: 60),
            ]
        )
    }

    private func makeModel(_ workout: Workout, clock: TestClock, box: Box) -> MultiPartRunViewModel {
        MultiPartRunViewModel(workout: workout, clock: clock, countdown: 0, onFinished: { box.records.append($0) })
    }

    @Test func shortSessionShowsSummaryButIsNotSaved() {
        let clock = TestClock()
        let box = Box()
        let model = makeModel(makeWorkout(), clock: clock, box: box)
        model.start()
        clock.advance(by: 2)
        model.current.refresh()
        model.stopEarly()
        #expect(model.record != nil)   // le récap s'affiche
        #expect(box.records.isEmpty)   // mais pas dans l'historique (< 5 s)
    }

    @Test func chainsAmrapRestAmrapThenReportsOneSession() {
        let clock = TestClock()
        let box = Box()
        let model = makeModel(makeWorkout(), clock: clock, box: box)
        #expect(model.partCount == 3)
        #expect(model.partLabel == "PARTIE 1 / 3")

        model.start()
        clock.advance(by: 61)
        model.current.refresh()
        #expect(model.partIndex == 1)
        #expect(model.current.workout.format == .intervals) // le repos
        #expect(model.partLabel == "PARTIE 2 / 3")
        #expect(box.records.isEmpty)

        clock.advance(by: 31)
        model.current.refresh()
        #expect(model.partIndex == 2)
        #expect(model.current.workout.capTime == 60)

        clock.advance(by: 61)
        model.current.refresh()
        #expect(model.isFinished)
        #expect(model.partIndex == 2)
        #expect(box.records.count == 1)
        #expect(box.records[0].duration >= 150)
        #expect(box.records[0].workout.followingParts.count == 2)
    }

    @Test func stoppingEarlyDoesNotAdvanceAndReportsWhatWasDone() {
        let clock = TestClock()
        let box = Box()
        let model = makeModel(makeWorkout(), clock: clock, box: box)
        model.start()
        clock.advance(by: 20)
        model.current.refresh()
        model.stopEarly()
        #expect(model.isFinished)
        #expect(model.partIndex == 0)
        #expect(box.records.count == 1)
        #expect(box.records[0].duration >= 19)
    }

    @Test func simpleWorkoutHasNoPartLabelAndFinishesNormally() {
        let clock = TestClock()
        let box = Box()
        let simple = Workout(name: "Cindy", format: .amrap, steps: [Step(type: .reps, movement: "Pull-ups", value: 5)], capTime: 60)
        let model = makeModel(simple, clock: clock, box: box)
        #expect(model.partLabel == nil)
        model.start()
        clock.advance(by: 61)
        model.current.refresh()
        #expect(model.isFinished)
        #expect(box.records.count == 1)
    }
}
