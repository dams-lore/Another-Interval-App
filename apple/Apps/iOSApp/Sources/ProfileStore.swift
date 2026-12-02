import Foundation
import Observation

/// Prénom de l'utilisateur, conservé sur l'iPhone (simple réglage local pour la bêta).
@MainActor @Observable
final class ProfileStore {
    private(set) var firstName: String
    private(set) var hasBeenAsked: Bool

    private let defaults: UserDefaults
    private static let nameKey = "profileFirstName"
    private static let askedKey = "profileFirstNameAsked"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        firstName = defaults.string(forKey: Self.nameKey) ?? ""
        hasBeenAsked = defaults.bool(forKey: Self.askedKey)
    }

    /// Enregistre le prénom (espaces retirés). Un prénom vide l'efface.
    func setFirstName(_ name: String) {
        firstName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        defaults.set(firstName, forKey: Self.nameKey)
        markAsked()
    }

    /// On ne redemande pas le prénom automatiquement une fois la question posée.
    func markAsked() {
        hasBeenAsked = true
        defaults.set(true, forKey: Self.askedKey)
    }
}
