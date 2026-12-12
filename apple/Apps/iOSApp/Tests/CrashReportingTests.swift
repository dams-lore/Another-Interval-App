import Testing
@testable import AnotherInterval

@Suite struct CrashReportingTests {
    @Test func startsOnlyWithConfigFileAndOnlyOnce() {
        #expect(CrashReporting.canStart(hasConfigFile: true, alreadyStarted: false))
        #expect(!CrashReporting.canStart(hasConfigFile: false, alreadyStarted: false))
        #expect(!CrashReporting.canStart(hasConfigFile: true, alreadyStarted: true))
    }

    @Test func debugBuildsDoNotSendCrashesByDefault() {
        #expect(!CrashReporting.shouldCollect(isDebugBuild: true))
        #expect(CrashReporting.shouldCollect(isDebugBuild: false))
    }

    @Test func debugBuildsCanOptInWithLaunchArgument() {
        #expect(CrashReporting.shouldCollect(isDebugBuild: true, arguments: ["-crashlytics-debug"]))
    }

    @Test func testCrashExistsOnlyInDebugBuilds() {
        let args = ["-crashlytics-crash-test"]
        #expect(CrashReporting.shouldCrashForTest(isDebugBuild: true, arguments: args))
        #expect(!CrashReporting.shouldCrashForTest(isDebugBuild: false, arguments: args))
        #expect(!CrashReporting.shouldCrashForTest(isDebugBuild: true, arguments: []))
    }
}
