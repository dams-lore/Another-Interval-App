import Testing
@testable import Domain

@Suite struct HeartRateZonesTests {
    @Test func bpmFallsInTheRightZone() {
        #expect(HeartRateZone.zone(for: 90) == .zone1)
        #expect(HeartRateZone.zone(for: 129) == .zone1)
        #expect(HeartRateZone.zone(for: 130) == .zone2)
        #expect(HeartRateZone.zone(for: 150) == .zone3)
        #expect(HeartRateZone.zone(for: 169) == .zone4)
        #expect(HeartRateZone.zone(for: 170) == .zone5)
        #expect(HeartRateZone.zone(for: 200) == .zone5)
    }

    @Test func timeInZonesAddsUpSeconds() {
        let samples = (0..<10).map { HRSample(t: Double($0), bpm: $0 < 4 ? 120 : 175) }
        let seconds = HeartRateZones.seconds(in: samples)
        #expect(seconds[.zone1] == 4)
        #expect(seconds[.zone5] == 6)
        #expect(seconds[.zone3] == nil)
    }

    @Test func aSensorGapIsNotCountedAsTimeInZone() {
        let seconds = HeartRateZones.seconds(in: [HRSample(t: 0, bpm: 150), HRSample(t: 60, bpm: 150)])
        #expect(seconds[.zone3] == 6)   // 5 s (plafond) + 1 s (dernière mesure)
    }

    @Test func labelsMatchTheDesign() {
        #expect(HeartRateZone.zone5.title == "Zone 5")
        #expect(HeartRateZone.zone5.rangeText == "170+ bpm")
        #expect(HeartRateZone.zone1.rangeText == "-130 bpm")
    }
}
