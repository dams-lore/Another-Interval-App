import Foundation
import Testing
import Domain
@testable import FeatureWorkoutRun

@MainActor @Suite struct SessionSummaryTests {
    private func record() -> SessionRecord {
        SessionRecord(
            workout: Workout(name: "WOD", format: .intervals, steps: [Step(type: .distance, movement: "Row", value: 250, unit: "m")]),
            startedAt: Date(timeIntervalSince1970: 0), duration: 75, roundsCompleted: 1,
            hrSamples: [HRSample(t: 0, bpm: 120), HRSample(t: 10, bpm: 160)],
            blockResults: [BlockResult(title: "250 m Row", start: 0, end: 62), BlockResult(title: "60 s Repos", start: 62, end: 75, isRest: true)]
        )
    }

    @Test func shareTextListsBlocksAndHeartRate() {
        let text = SessionSummaryView.shareText(for: record())
        #expect(text.contains("WOD — 01:15"))
        #expect(text.contains("• 250 m Row : 01:02"))
        #expect(text.contains("FC moy. 140 · max 160 bpm"))
    }
}
