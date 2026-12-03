import Foundation
import Observation
import Domain

/// Prénom de l'utilisateur, conservé sur l'iPhone (simple réglage local pour la bêta).
@MainActor @Observable
final class ProfileStore {
    private(set) var firstName: String
    private(set) var hasBeenAsked: Bool
    /// Records de course (VMA, 5 / 10 / 15 km) : base des allures cibles. Vide au départ, mis à jour par l'utilisateur.
    private(set) var runner: RunnerProfile

    private let defaults: UserDefaults
    private static let nameKey = "profileFirstName"
    private static let askedKey = "profileFirstNameAsked"
    private static let runnerKey = "runnerProfile"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        firstName = defaults.string(forKey: Self.nameKey) ?? ""
        hasBeenAsked = defaults.bool(forKey: Self.askedKey)
        runner = defaults.data(forKey: Self.runnerKey).flatMap { try? JSONDecoder().decode(RunnerProfile.self, from: $0) } ?? RunnerProfile()
    }

    func setRunner(_ profile: RunnerProfile) {
        runner = profile
        if let data = try? JSONEncoder().encode(profile) { defaults.set(data, forKey: Self.runnerKey) }
    }

    /// Résumé affiché sous « Running Records ».
    var runningRecordsSummary: String {
        var parts: [String] = []
        if let vma = runner.vma {
            parts.append(String(format: "VMA %.1f km/h", vma))
        }
        if let five = runner.fiveKSeconds { parts.append("5k " + RecordTime.format(five)) }
        if let ten = runner.tenKSeconds { parts.append("10k " + RecordTime.format(ten)) }
        if let fifteen = runner.fifteenKSeconds { parts.append("15k " + RecordTime.format(fifteen)) }
        return parts.isEmpty ? "VMA · 5k · 10k · 15k" : parts.joined(separator: " · ")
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
