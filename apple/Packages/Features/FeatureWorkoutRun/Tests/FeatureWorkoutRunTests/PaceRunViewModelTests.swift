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
