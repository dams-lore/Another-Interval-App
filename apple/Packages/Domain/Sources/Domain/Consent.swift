import Foundation

/// Types de consentement demandés à l'utilisateur.
public enum ConsentType: String, Sendable, Codable, Equatable {
    case aiPhotoImport = "ai_photo_import"
    case analytics

    /// Version du texte affiché : à changer quand le texte change (il faudra alors redemander).
    public var currentVersion: String { "2026-11-30" }
}

/// Consentement de l'utilisateur (spec § 4). Implémenté dans DataLayer (serveur), faux dans les tests.
public protocol ConsentService: Sendable {
    func hasConsent(_ type: ConsentType) async throws -> Bool
    func grant(_ type: ConsentType) async throws
}
