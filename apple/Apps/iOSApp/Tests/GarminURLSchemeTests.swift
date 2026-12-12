import Foundation
import Testing
@testable import AnotherInterval

@Suite struct GarminURLSchemeTests {
    @Test func schemeFollowsTheBundleIdentifier() {
        #expect(AppConfig.urlScheme(forBundleIdentifier: "app.anotherinterval.ios.debug") == "app.anotherinterval.ios.debug")
        #expect(AppConfig.urlScheme(forBundleIdentifier: "app.anotherinterval.ios.adhoc") == "app.anotherinterval.ios.adhoc")
    }

    @Test func schemeFallsBackToTheReleaseBundleIdentifier() {
        #expect(AppConfig.urlScheme(forBundleIdentifier: nil) == "app.anotherinterval.ios")
    }

    @Test func runningAppDeclaresItsSchemeInInfoPlist() throws {
        let types = try #require(Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]])
        let schemes = types.flatMap { ($0["CFBundleURLSchemes"] as? [String]) ?? [] }
        #expect(schemes.contains(AppConfig.garminURLScheme))
    }
}
