import Foundation

public enum StepType: String, Sendable, Codable, Equatable, CaseIterable {
    case reps
    case distance
    case time
}

/// Un bloc de séance. Pour `type == .time`, `value` est en secondes.
public struct Step: Sendable, Codable, Equatable, Identifiable {
    public var id: UUID
    public var type: StepType
    public var movement: String
    public var value: Double
    public var unit: String?
    public var weight: Double?
    public var height: Double?
    public var targetPace: Double?
    public var targetHR: Int?
    public var notes: String?
    /// Intensité en pourcentage d'une référence (VMA, allure 15 km…) ; l'allure cible se calcule avec le profil.
    public var intensity: Intensity?
    /// Pour un repos : durée calculée d'après le temps de travail précédent, ou repos libre.
    public var restRule: RestRule?
    /// Every X : l'étape ne démarre qu'à cette seconde de l'intervalle (« minutes 4-5 » → 180), même si la précédente est finie plus tôt.
    public var startOffset: TimeInterval?
    /// Every X : valeur ajoutée à chaque set terminé (« +2 cal, +2 burpees »).
    public var progression: Double?
    /// Every X : valeur de départ alternative (ex. 30 cal au lieu de 42), choisie avant le départ.
    public var alternateValue: Double?
    /// For Time : les étapes consécutives qui portent le même `repeatCount` forment un groupe répété N fois
    /// (« 600 m ski, ×10 [4 burpees, 6 squats, 8 swings], 300 m ski »).
    public var repeatCount: Int?

    public init(
        id: UUID = UUID(),
        type: StepType,
        movement: String,
        value: Double,
        unit: String? = nil,
        weight: Double? = nil,
        height: Double? = nil,
        targetPace: Double? = nil,
        targetHR: Int? = nil,
        notes: String? = nil,
        intensity: Intensity? = nil,
        restRule: RestRule? = nil,
        startOffset: TimeInterval? = nil,
        progression: Double? = nil,
        alternateValue: Double? = nil,
        repeatCount: Int? = nil
    ) {
        self.id = id
        self.type = type
        self.movement = movement
        self.value = value
        self.unit = unit
        self.weight = weight
        self.height = height
        self.targetPace = targetPace
        self.targetHR = targetHR
        self.notes = notes
        self.intensity = intensity
        self.restRule = restRule
        self.startOffset = startOffset
        self.progression = progression
        self.alternateValue = alternateValue
        self.repeatCount = repeatCount
    }

    /// Vrai si la valeur change d'un set à l'autre ou si un départ alternatif existe.
    public var isProgressive: Bool { (progression ?? 0) != 0 || alternateValue != nil }

    /// Valeur pour le set `setIndex` (0 = premier) : départ (ou départ alternatif) + progression × sets terminés.
    public func amount(forSet setIndex: Int, useAlternate: Bool = false) -> Double {
        let start = useAlternate ? (alternateValue ?? value) : value
        return start + (progression ?? 0) * Double(max(0, setIndex))
    }

    /// Copie de l'étape avec la valeur du set `setIndex` (le reste est inchangé).
    public func resolved(forSet setIndex: Int, useAlternate: Bool = false) -> Step {
        var copy = self
        copy.value = amount(forSet: setIndex, useAlternate: useAlternate)
        return copy
    }
}
