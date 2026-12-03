import Foundation
import Domain
import Backend

/// Import de séance par photo via le serveur (la clé de l'IA reste côté serveur) :
/// serveur -> mapping -> validation (Domain).
public struct SupabaseWorkoutImportService: WorkoutImportService {
    private let client: SupabaseClient
    private let clock: any AppClock

    public init(client: SupabaseClient, clock: any AppClock = SystemClock()) {
        self.client = client
        self.clock = clock
    }

    public func importWorkout(imageData: Data, mimeType: String) async throws -> Workout {
        let now = clock.now()
        let today = Self.dateString(now)
        do {
            let result = try await client.importWorkout(imageData: imageData, mimeType: mimeType, today: today)
            let workout = try WorkoutImportMapper.workout(from: result.workout, defaultName: "WOD \(today)", now: now)
            try workout.validate()
            return workout
        } catch let error as ImportError {
            throw Self.domainError(for: error)
        } catch is URLError {
            throw DomainError.offline
        }
    }

    static func domainError(for error: ImportError) -> DomainError {
        switch error {
        case .consentRequired:
            .consentRequired
        case .quotaExceeded:
            .quotaExceeded
        case .disabled:
            .validation("L'import par photo est momentanément indisponible. Réessaie plus tard.")
        case .notAuthenticated:
            .notAuthenticated
        case .invalidResponse:
            .validation("Réponse inattendue du serveur. Réessaie.")
        case .server(let code):
            code == "invalid_ai_output"
                ? .validation("L'IA n'a pas renvoyé une séance lisible. Essaie avec une photo plus nette.")
                : .validation("Erreur du serveur (\(code)). Réessaie.")
        }
    }

    static func dateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "dd/MM/yyyy"
        return formatter.string(from: date)
    }
}

/// Consentements enregistrés sur le serveur (preuve horodatée, versionnée).
public struct SupabaseConsentService: ConsentService {
    private let client: SupabaseClient

    public init(client: SupabaseClient) {
        self.client = client
    }

    public func hasConsent(_ type: ConsentType) async throws -> Bool {
        do {
            return try await client.hasConsent(type: type.rawValue)
        } catch is URLError {
            throw DomainError.offline
        }
    }

    public func grant(_ type: ConsentType) async throws {
        do {
            try await client.grantConsent(type: type.rawValue, version: type.currentVersion)
        } catch is URLError {
            throw DomainError.offline
        }
    }
}
