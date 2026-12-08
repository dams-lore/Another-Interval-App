import Foundation
import Domain

/// Consentement factice (tests sans serveur).
public actor FakeConsentService: ConsentService {
    public private(set) var granted: Set<ConsentType>
    public private(set) var grantCount = 0
    private let failure: DomainError?

    public init(granted: Set<ConsentType> = [], failure: DomainError? = nil) {
        self.granted = granted
        self.failure = failure
    }

    public func hasConsent(_ type: ConsentType) async throws -> Bool {
        if let failure { throw failure }
        return granted.contains(type)
    }

    public func grant(_ type: ConsentType) async throws {
        if let failure { throw failure }
        granted.insert(type)
        grantCount += 1
    }
}
