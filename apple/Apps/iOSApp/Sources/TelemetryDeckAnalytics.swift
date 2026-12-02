import Foundation
import Domain
import TelemetryDeck

/// Statistiques anonymes via TelemetryDeck. N'envoie que des événements du Domain (formats et chiffres).
struct TelemetryDeckAnalytics: AnalyticsService {
    init(appID: String) {
        TelemetryDeck.initialize(config: TelemetryDeck.Config(appID: appID))
    }

    func track(_ event: AnalyticsEvent) {
        TelemetryDeck.signal(event.name, parameters: event.parameters)
    }
}
