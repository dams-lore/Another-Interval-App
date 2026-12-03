import Testing
@testable import Domain

@Suite struct DistanceTrackerTests {
    // 0,0001° de latitude ≈ 11,13 m
    private func sample(_ t: Double, lat: Double, acc: Double = 5) -> LocationSample {
        LocationSample(t: t, latitude: lat, longitude: 2.0, accuracy: acc)
    }

    @Test func haversineOneDegreeLatitude() {
        let d = sample(0, lat: 48).distance(to: sample(1, lat: 49))
        #expect(abs(d - 111_195) < 200)
    }

    @Test func accumulatesDistance() {
        var tracker = DistanceTracker()
        for i in 0...10 { tracker.add(sample(Double(i), lat: 48 + Double(i) * 0.00004)) } // ≈ 4,45 m/s
        #expect(abs(tracker.distanceMeters - 44.5) < 1)
        let speed = try! #require(tracker.currentSpeedKmh)
        #expect(abs(speed - 16.0) < 0.5)
    }

    @Test func ignoresInaccuratePoints() {
        var tracker = DistanceTracker()
        tracker.add(sample(0, lat: 48))
        tracker.add(sample(1, lat: 48.001, acc: 80))
        tracker.add(sample(2, lat: 48.00004))
        #expect(tracker.distanceMeters < 6)
    }

    @Test func ignoresGPSJumps() {
        var tracker = DistanceTracker()
        tracker.add(sample(0, lat: 48))
        tracker.add(sample(1, lat: 48.01)) // 1,1 km en 1 s
        #expect(tracker.distanceMeters == 0)
    }

    @Test func noSpeedWithoutEnoughPoints() {
        var tracker = DistanceTracker()
        tracker.add(sample(0, lat: 48))
        #expect(tracker.currentSpeedKmh == nil)
    }

    @Test func resetClears() {
        var tracker = DistanceTracker()
        tracker.add(sample(0, lat: 48)); tracker.add(sample(5, lat: 48.0002))
        tracker.reset()
        #expect(tracker.distanceMeters == 0)
    }

    @Test func formatting() {
        #expect(PaceFormat.pace(secondsPerKm: 270) == "4:30")
        #expect(PaceFormat.pace(secondsPerKm: 0) == "--:--")
        #expect(PaceFormat.speed(kmh: 14.23) == "14,2")
    }
}
