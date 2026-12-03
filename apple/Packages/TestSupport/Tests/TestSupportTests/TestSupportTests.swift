import Testing
import Domain
import TestSupport

@Suite struct TestSupportTests {
    @Test func clockAdvancesOnlyWhenAsked() {
        let clock = TestClock()
        let start = clock.now()
        #expect(clock.now() == start)
        clock.advance(by: 90)
        #expect(clock.now().timeIntervalSince(start) == 90)
    }
}

@Suite struct RecordingAnalyticsTests {
    @Test func keepsEventsInOrder() {
        let analytics = RecordingAnalytics()
        analytics.track(.appLaunched)
        analytics.track(.photoImportOpened)
        #expect(analytics.events.map(\.name) == ["app_launched", "photo_import_opened"])
    }
}
