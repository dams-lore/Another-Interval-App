import Foundation
import Domain

/// GPS factice : les tests fixent `latest` à la main.
@MainActor
public final class FakeLocationSource: LocationSource {
    public var latest: LocationSample?
    public var isAuthorized = true
    public private(set) var startCount = 0
    public private(set) var stopCount = 0

    public init() {}

    public func start() { startCount += 1 }
    public func stop() { stopCount += 1 }
}
