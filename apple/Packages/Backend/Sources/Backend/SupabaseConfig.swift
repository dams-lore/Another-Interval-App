import Foundation

/// Adresse du projet Supabase et clé **publique** (la sécurité repose sur les règles RLS, pas sur cette clé).
public struct SupabaseConfig: Sendable, Equatable {
    public let url: URL
    public let publishableKey: String

    public init(url: URL, publishableKey: String) {
        self.url = url
        self.publishableKey = publishableKey
    }

    /// `nil` si l'adresse ou la clé est vide (configuration manquante).
    public init?(host: String, publishableKey: String) {
        guard !host.isEmpty, !publishableKey.isEmpty, let url = URL(string: "https://\(host)") else { return nil }
        self.init(url: url, publishableKey: publishableKey)
    }
}
