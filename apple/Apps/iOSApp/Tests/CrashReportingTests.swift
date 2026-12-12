import Testing
@testable import AnotherInterval

@Suite struct CrashReportingTests {
    @Test func startsOnlyWithConfigFileAndOnlyOnce() {
        #expect(CrashReporting.canStart(hasConfigFile: true, alreadyStarted: false))
        #expect(!CrashReporting.canStart(hasConfigFile: false, alreadyStarted: false))
        #expect(!CrashReporting.canStart(hasConfigFile: true, alreadyStarted: true))
    }

    @Test func debugBuildsDoNotSendCrashes() {
        #expect(!CrashReporting.shouldCollect(isDebugBuild: true))
        #expect(CrashReporting.shouldCollect(isDebugBuild: false))
    }
}
