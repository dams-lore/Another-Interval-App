import Foundation
import Observation
import Domain

/// ViewModel de l'import par photo : ne connaît que le protocole `WorkoutImportService`.
@MainActor @Observable
public final class PhotoImportViewModel {
    public enum Status: Equatable {
        case idle
        case checking
        /// L'utilisateur doit accepter l'envoi de sa photo à l'IA avant d'importer.
        case needsConsent
        case analysing
        case review(Workout)
        case failed(String)
    }

    public private(set) var status: Status = .idle
    private let service: any WorkoutImportService
    private let consent: any ConsentService

    public init(service: any WorkoutImportService, consent: any ConsentService) {
        self.service = service
        self.consent = consent
    }

    /// À l'ouverture de l'écran : demande le consentement s'il n'a pas encore été donné.
    public func prepare() async {
        guard status == .idle else { return }
        status = .checking
        do {
            status = try await consent.hasConsent(.aiPhotoImport) ? .idle : .needsConsent
        } catch {
            status = .failed(Self.message(for: error))
        }
    }

    public func acceptConsent() async {
        do {
            try await consent.grant(.aiPhotoImport)
            status = .idle
        } catch {
            status = .failed(Self.message(for: error))
        }
    }

    public func importPhoto(data: Data, mimeType: String = "image/jpeg") async {
        status = .analysing
        do {
            let workout = try await service.importWorkout(imageData: data, mimeType: mimeType)
            status = .review(workout)
        } catch DomainError.consentRequired {
            status = .needsConsent
        } catch {
            status = .failed(Self.message(for: error))
        }
    }

    /// Change le titre de la séance lue (écran de confirmation).
    public func rename(_ name: String) {
        guard case .review(var workout) = status else { return }
        workout.name = name
        status = .review(workout)
    }

    public func fail(_ message: String) { status = .failed(message) }

    public func reset() { status = .idle }

    static func message(for error: Error) -> String {
        guard let error = error as? DomainError else { return "Une erreur est survenue. Réessaie." }
        switch error {
        case .validation(let message): return message
        case .offline: return "Pas de connexion Internet. Réessaie une fois en ligne."
        case .quotaExceeded: return "Tu as utilisé tous tes imports gratuits."
        case .consentRequired: return "Ton accord est nécessaire pour envoyer la photo à l'IA."
        case .premiumRequired: return "Cette fonction demande l'abonnement premium."
        case .notAuthenticated: return "Connecte-toi pour importer une séance."
        case .notFound: return "Séance introuvable."
        }
    }
}
