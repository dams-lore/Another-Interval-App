import Foundation
import Testing
import Domain
import TestSupport
@testable import FeatureWorkoutRun

@MainActor @Suite struct PaceRunViewModelTests {
    private let profile = RunnerProfile(fiveKSeconds: 1500) // 5 km en 25:00 = 12 km/h

    private func workout(intensity: Intensity? = Intensity(reference: .speed5k, percent: 100)) -> Workout {
        Workout(name: "Fractionné", format: .intervals, steps: [
            Step(type: .distance, movement: "Run", value: 1000, unit: "m", intensity: intensity),
            Step(type: .time, movement: "Repos", value: 60, unit: "s"),
        ], rounds: 2)
    }

    private func sample(_ t: Double, _ i: Int) -> LocationSample {
        LocationSample(t: t, latitude: 48 + Double(i) * 0.00004, longitude: 2, accuracy: 5)
    }

    @Test func showsTargetPaceFromProfile() {
        let clock = TestClock()
        let model = RunViewModel(workout: workout(), clock: clock, countdown: 0, profile: profile, location: FakeLocationSource())
        model.start()
        #expect(model.showsPace)
        #expect(model.targetPaceText == "12,0 km/h · 5:00 /km")
        #expect(model.distanceProgressText == "0 / 1000 m")
    }

    @Test func noTargetWithoutIntensity() {
        let model = RunViewModel(workout: workout(intensity: nil), clock: TestClock(), countdown: 0, profile: profile, location: FakeLocationSource())
        model.start()
        #expect(model.targetPaceText == nil)
    }

    @Test func startsAndStopsLocation() {
        let clock = TestClock()
        let gps = FakeLocationSource()
        let model = RunViewModel(workout: workout(), clock: clock, countdown: 0, profile: profile, location: gps)
        model.start()
        #expect(gps.startCount == 1)
        model.stop()
        #expect(gps.stopCount == 1)
    }

    @Test func accumulatesDistanceAndSpeedFromGPS() {
        let clock = TestClock()
        let gps = FakeLocationSource()
        let model = RunViewModel(workout: workout(), clock: clock, countdown: 0, profile: profile, location: gps)
        model.start()
        for i in 0...6 {
            gps.latest = sample(Double(i), i)
            model.refresh()
            clock.advance(by: 1)
        }
        #expect(model.distanceProgressText == "27 / 1000 m")
        #expect(model.realPaceText?.hasPrefix("16,") == true)
    }

    @Test func noPaceOnTimedBlock() {
        let clock = TestClock()
        let model = RunViewModel(workout: workout(), clock: clock, countdown: 0, profile: profile, location: FakeLocationSource())
        model.start()
        model.skip() // bloc « Repos »
        #expect(model.showsPace == false)
        #expect(model.realPaceText == nil)
    }

    @Test func flagsDeniedLocation() {
        let gps = FakeLocationSource()
        gps.isAuthorized = false
        let model = RunViewModel(workout: workout(), clock: TestClock(), countdown: 0, profile: profile, location: gps)
        model.start()
        #expect(model.locationDenied)
    }
}

@MainActor @Suite struct HeartRateRunTests {
    private func workout() -> Workout {
        Workout(name: "AMRAP", format: .amrap, steps: [Step(type: .reps, movement: "Squat", value: 10)], capTime: 60,
                followingParts: [.rest(seconds: 30)])
    }

    @Test func recordsOneSamplePerSecondWhileRunning() {
        let clock = TestClock()
        let hr = FakeHeartRateSource(bpm: 140)
        let model = RunViewModel(workout: Workout(name: "A", format: .amrap, steps: [Step(type: .reps, movement: "Squat", value: 10)], capTime: 60),
                                 clock: clock, countdown: 0, heartRate: hr)
        model.start()
        for _ in 0..<5 { clock.advance(by: 1); model.refresh() }
        #expect(model.hrSamples.count >= 5)
        #expect(model.hrSamples.allSatisfy { $0.bpm == 140 })
        #expect(model.currentBPM == 140)
    }

    @Test func noSamplesWithoutSensor() {
        let clock = TestClock()
        let model = RunViewModel(workout: Workout(name: "A", format: .amrap, steps: [Step(type: .reps, movement: "Squat", value: 10)], capTime: 60),
                                 clock: clock, countdown: 0, heartRate: FakeHeartRateSource(bpm: nil))
        model.start()
        for _ in 0..<3 { clock.advance(by: 1); model.refresh() }
        #expect(model.hrSamples.isEmpty)
        #expect(model.currentBPM == nil)
    }

    @Test func multiPartMergesSamplesOnOneTimeline() {
        let clock = TestClock()
        let box = Box()
        let hr = FakeHeartRateSource(bpm: 150)
        let model = MultiPartRunViewModel(workout: workout(), clock: clock, countdown: 0, heartRate: hr, onFinished: { box.records.append($0) })
        model.start()
        for _ in 0..<62 { clock.advance(by: 1); model.current.refresh() } // fin de l'AMRAP (60 s) puis repos
        for _ in 0..<31 { clock.advance(by: 1); model.current.refresh() }
        #expect(box.records.count == 1)
        let samples = box.records[0].hrSamples
        #expect(samples.count > 60)
        #expect(samples.map(\.t) == samples.map(\.t).sorted())
        #expect((samples.last?.t ?? 0) > 60) // la partie repos est décalée après l'AMRAP
    }

    private final class Box { var records: [SessionRecord] = [] }
}

@MainActor @Suite struct BlockRecordingTests {
    private func run(_ workout: Workout, advance seconds: [Double], model: (RunViewModel, TestClock) -> Void = { _, _ in }) -> SessionRecord? {
        let clock = TestClock()
        var result: SessionRecord?
        let vm = RunViewModel(workout: workout, clock: clock, countdown: 0, onFinished: { result = $0 })
        vm.start()
        for step in seconds { clock.advance(by: step); vm.refresh(); model(vm, clock) }
        vm.stop()
        return result
    }

    @Test func intervalsRecordOneBlockPerStep() {
        let workout = Workout(name: "I", format: .intervals, steps: [
            Step(type: .time, movement: "Run", value: 30), Step(type: .time, movement: "Repos", value: 10),
        ], rounds: 2)
        let record = run(workout, advance: [31, 11, 31, 5])
        let blocks = record?.blockResults ?? []
        #expect(blocks.count >= 3)
        #expect(blocks.first?.title == "30 s Run")
        #expect(blocks.contains { $0.isRest })
        #expect(blocks.map(\.start) == blocks.map(\.start).sorted())
    }

    @Test func amrapRecordsOneBlockPerRound() {
        let workout = Workout(name: "A", format: .amrap, steps: [Step(type: .reps, movement: "Squat", value: 10)], capTime: 600)
        let record = run(workout, advance: [20, 20], model: { vm, _ in vm.completeRound() })
        #expect((record?.blockResults.count ?? 0) >= 2)
        #expect(record?.blockResults.first?.title == "Tour 1")
    }

    @Test func forTimeWithoutRoundsFinishesWithOneTap() {
        let clock = TestClock()
        var result: SessionRecord?
        let workout = Workout(name: "WB", format: .forTime, steps: [Step(type: .reps, movement: "Wall Ball", value: 150)])
        let vm = RunViewModel(workout: workout, clock: clock, countdown: 0, onFinished: { result = $0 })
        vm.start()
        clock.advance(by: 30); vm.refresh()
        #expect(vm.advanceLabel == "✓  Terminé")
        vm.advance()
        #expect(vm.isFinished)
        #expect(result?.duration == 30)
        #expect(result?.blockResults.count == 1)
        #expect(result?.blockResults.first?.title == "150 Wall Ball")
    }

    @Test func noPaceOnRowingBlock() {
        let workout = Workout(name: "R", format: .intervals, steps: [Step(type: .distance, movement: "Row", value: 250, unit: "m")], rounds: 1)
        let vm = RunViewModel(workout: workout, clock: TestClock(), countdown: 0, location: FakeLocationSource())
        vm.start()
        #expect(vm.showsPace == false)
    }

    @Test func multiPartKeepsBlocksOnOneTimeline() {
        let clock = TestClock()
        let workout = Workout(name: "M", format: .amrap, steps: [Step(type: .reps, movement: "Squat", value: 5)], capTime: 30,
                              followingParts: [.rest(seconds: 20)])
        let model = MultiPartRunViewModel(workout: workout, clock: clock, countdown: 0)
        model.start()
        for _ in 0..<55 { clock.advance(by: 1); model.current.refresh() }
        let blocks = model.record?.blockResults ?? []
        #expect(model.record != nil)
        #expect(blocks.count >= 2)
        #expect(blocks.map(\.partIndex).contains(1))
        #expect((blocks.last?.start ?? 0) >= 30)
    }
}
