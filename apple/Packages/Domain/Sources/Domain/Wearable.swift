import Foundation

/// Une donnée affichée sur la montre (déjà mise en forme par l'iPhone : « CAL » / « 12 »).
public struct WatchMetric: Sendable, Equatable {
    public let label: String
    public let value: String
    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}

/// État de la séance Every X envoyé à la montre (message `workout_state`, protocole v2,
/// voir `watch-garmin/README.md`). La montre n'a aucune logique : elle affiche ce que l'iPhone envoie.
public struct WatchState: Sendable, Equatable {
    /// Numéros à partir de 1 ; `stepIndex` vaut 0 pendant le repos.
    public var setIndex: Int
    public var setCount: Int
    public var stepIndex: Int
    public var stepCount: Int
    public var stepTitle: String
    /// Secondes restantes avant le prochain set.
    public var remaining: Int
    /// Durée d'un set en secondes.
    public var duration: Int
    public var resting: Bool
    public var isPaused: Bool
    /// 3 données au maximum (la montre n'a pas la place pour plus).
    public var metrics: [WatchMetric]

    public static let maxMetrics = 3

    public init(
        setIndex: Int, setCount: Int, stepIndex: Int, stepCount: Int, stepTitle: String,
        remaining: Int, duration: Int, resting: Bool, isPaused: Bool, metrics: [WatchMetric]
    ) {
        self.setIndex = setIndex
        self.setCount = setCount
        self.stepIndex = stepIndex
        self.stepCount = stepCount
        self.stepTitle = stepTitle
        self.remaining = max(0, remaining)
        self.duration = max(0, duration)
        self.resting = resting
        self.isPaused = isPaused
        self.metrics = Array(metrics.prefix(Self.maxMetrics))
    }

    /// Message tel qu'envoyé à la montre (types simples : nombres, texte, booléens, tableaux).
    public var message: [String: any Sendable] {
        [
            "type": "workout_state",
            "mode": "everyx",
            "setIndex": setIndex,
            "setCount": setCount,
            "stepIndex": stepIndex,
            "stepCount": stepCount,
            "stepTitle": stepTitle,
            "remaining": remaining,
            "duration": duration,
            "resting": resting,
            "isPaused": isPaused,
            "metrics": metrics.map { ["l": $0.label, "v": $0.value] },
        ]
    }
}

/// Action demandée depuis la montre (message `user_action`).
public enum WatchAction: String, Sendable, Equatable {
    case stepDone = "step_done"
    case undo
    case pause

    /// `nil` si le message n'est pas une action connue (message ignoré).
    public init?(message: [String: Any]) {
        guard message["type"] as? String == "user_action",
              let raw = message["action"] as? String,
              let action = WatchAction(rawValue: raw) else { return nil }
        self = action
    }
}

/// Lien avec une montre (Garmin aujourd'hui). L'implémentation vit hors de Domain.
@MainActor
public protocol WearableLink: AnyObject {
    /// Vrai si la montre est joignable.
    var isConnected: Bool { get }
    /// Texte d'état pour l'écran de départ (« Connecter », « Forerunner · non connectée », nom de la montre).
    var statusText: String { get }
    /// Lance le choix de la montre (appairage).
    func selectDevice()
    /// Envoie l'état courant (la montre garde le dernier reçu).
    func send(_ state: WatchState)
    /// Appelé quand l'athlète fait une action sur la montre.
    func setActionHandler(_ handler: @escaping @MainActor (WatchAction) -> Void)
}
