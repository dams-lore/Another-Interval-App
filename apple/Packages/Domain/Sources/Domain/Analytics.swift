import Foundation

/// Un événement de statistiques anonymes. **Jamais de donnée personnelle** : pas de nom de séance,
/// pas d'identifiant, pas de contenu de photo ; seulement des formats et des chiffres.
public struct AnalyticsEvent: Sendable, Equatable {
    public let name: String
    public let parameters: [String: String]

    public init(name: String, parameters: [String: String] = [:]) {
        self.name = name
        self.parameters = parameters
    }

    public static let appLaunched = AnalyticsEvent(name: "app_launched")
    public static let photoImportOpened = AnalyticsEvent(name: "photo_import_opened")

    public static func workoutStarted(format: WorkoutFormat, source: WorkoutSource) -> AnalyticsEvent {
        AnalyticsEvent(name: "workout_started", parameters: ["format": format.rawValue, "source": source.rawValue])
    }

    /// `completedSets` : uniquement pour les séances « Every X ».
    public static func workoutFinished(format: WorkoutFormat, durationMinutes: Int, completedSets: Int?) -> AnalyticsEvent {
        var parameters = ["format": format.rawValue, "duration_minutes": String(durationMinutes)]
        if let completedSets { parameters["completed_sets"] = String(completedSets) }
        return AnalyticsEvent(name: "workout_finished", parameters: parameters)
    }

    public static func photoImportConfirmed(format: WorkoutFormat) -> AnalyticsEvent {
        AnalyticsEvent(name: "photo_import_confirmed", parameters: ["format": format.rawValue])
    }
}

/// Envoi des statistiques. Implémenté dans l'app (TelemetryDeck), neutre dans les tests.
public protocol AnalyticsService: Sendable {
    func track(_ event: AnalyticsEvent)
}

/// Ne fait rien (tests, ou identifiant non configuré).
public struct NoAnalytics: AnalyticsService {
    public init() {}
    public func track(_ event: AnalyticsEvent) {}
}
