import Foundation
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

    @Test func ignoresGPSDriftWhenStationary() {
        var tracker = DistanceTracker()
        for i in 0...20 { tracker.add(sample(Double(i), lat: 48 + Double(i % 2) * 0.000005)) } // ≈ 0,5 m de bruit
        #expect(tracker.distanceMeters == 0)
        #expect((tracker.currentSpeedKmh ?? 0) < 0.5)
    }

    @Test func detectsRunLikeMovements() {
        #expect(Step(type: .distance, movement: "Run", value: 400).isRunLike)
        #expect(Step(type: .distance, movement: "Course à pied", value: 400).isRunLike)
        #expect(!Step(type: .distance, movement: "Row", value: 250).isRunLike)
        #expect(!Step(type: .distance, movement: "SkiErg", value: 500).isRunLike)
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

@Suite struct BlockResultTests {
    @Test func oldRecordsDecodeWithoutBlocks() throws {
        let record = SessionRecord(workout: Workout(name: "A", format: .forTime, steps: [Step(type: .reps, movement: "Squat", value: 5)]),
                                   startedAt: Date(timeIntervalSince1970: 0), duration: 10)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(record)) as! [String: Any]
        json.removeValue(forKey: "blockResults")
        let data = try JSONSerialization.data(withJSONObject: json)
        let decoded = try JSONDecoder().decode(SessionRecord.self, from: data)
        #expect(decoded.blockResults.isEmpty)
    }

    @Test func movementTotalsAddUpQuantitiesAndTimeOfSingleMovementBlocks() {
        let row = BlockItem(movement: "Row", meters: 250)
        let wall = BlockItem(movement: "Wall Ball", reps: 150)
        let blocks = [
            BlockResult(title: "250 m Row", start: 0, end: 60, items: [row]),
            BlockResult(title: "Repos", start: 60, end: 90, isRest: true),
            BlockResult(title: "250 m Row", start: 90, end: 140, items: [row]),
            BlockResult(title: "150 Wall Ball", start: 140, end: 400, items: [wall]),
            BlockResult(title: "Tour 1", start: 400, end: 500, items: [row, wall]),
        ]
        let totals = blocks.movementSummaries
        #expect(totals.map(\.movement) == ["Row", "Wall Ball"])
        #expect(totals[0].occurrences == 3)
        #expect(totals[0].meters == 750)
        #expect(totals[0].duration == 110)   // le bloc mixte n'est pas compté dans le temps
        #expect(totals[1].reps == 300)
        #expect(totals[1].duration == 260)
    }

    @Test func movementRangesCoverEveryBlockOfTheMovement() {
        let row = BlockItem(movement: "Row", meters: 250)
        let blocks = [
            BlockResult(title: "250 m Row", start: 0, end: 60, items: [row]),
            BlockResult(title: "Repos", start: 60, end: 90, isRest: true),
            BlockResult(title: "250 m Row", start: 90, end: 140, items: [row]),
            BlockResult(title: "150 Wall Ball", start: 140, end: 400, items: [BlockItem(movement: "Wall Ball", reps: 150)]),
        ]
        #expect(blocks.ranges(forMovement: "Row") == [0...60, 90...140])
        #expect(blocks.ranges(forMovement: "Wall Ball") == [140...400])
    }

    @Test func everyXMovementRangesFollowSetStartsAndSplits() {
        let sets = [
            SetResult(setIndex: 0, splits: [StepSplit(stepIndex: 0, movement: "Row", duration: 100), StepSplit(stepIndex: 1, movement: "Burpees", duration: 50)], completionTime: 150, interval: 300),
            SetResult(setIndex: 1, splits: [StepSplit(stepIndex: 0, movement: "Row", duration: 90)], completionTime: nil, interval: 300),
        ]
        let summary = EveryXSummary(results: sets, totalSets: 2)
        #expect(summary.ranges(forMovement: "Row") == [0...100, 300...390])
        #expect(summary.ranges(forMovement: "Burpees") == [100...150])
    }

    @Test func oldBlocksDecodeWithoutItems() throws {
        let block = BlockResult(title: "X", start: 0, end: 5, items: [BlockItem(movement: "Row", meters: 10)])
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(block)) as! [String: Any]
        json.removeValue(forKey: "items")
        let decoded = try JSONDecoder().decode(BlockResult.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.items.isEmpty)
    }

    @Test func blocksRoundTrip() throws {
        let block = BlockResult(title: "250 m Row", start: 0, end: 62)
        var record = SessionRecord(workout: Workout(name: "A", format: .intervals, steps: [Step(type: .distance, movement: "Row", value: 250, unit: "m")]),
                                   startedAt: Date(timeIntervalSince1970: 0), duration: 62)
        record.blockResults = [block]
        let decoded = try JSONDecoder().decode(SessionRecord.self, from: JSONEncoder().encode(record))
        #expect(decoded.blockResults == [block])
        #expect(block.duration == 62)
        #expect(block.range == 0...62)
    }
}
