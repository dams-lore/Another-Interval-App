import Foundation

/// Erreurs du serveur d'import.
public enum ImportError: Error, Sendable, Equatable {
    case notAuthenticated
    case consentRequired
    case quotaExceeded
    case disabled
    case invalidResponse
    case server(String)
}
