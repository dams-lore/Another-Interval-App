import Foundation
import Domain

/// Garde les événements reçus (tests sans réseau).
public final class RecordingAnalytics: AnalyticsService, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [AnalyticsEvent] = []

    public init() {}

    public var events: [AnalyticsEvent] { lock.withLock { storage } }

    public func track(_ event: AnalyticsEvent) {
        lock.withLock { storage.append(event) }
    }
}
