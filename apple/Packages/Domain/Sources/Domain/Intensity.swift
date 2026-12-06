import Foundation

/// Référence d'une intensité exprimée en pourcentage (« 95 % de la vitesse 15 km », « 90 % de la VMA »).
public enum IntensityReference: String, Sendable, Codable, Equatable, CaseIterable {
    case vma
    case speed5k
    case speed10k
    case speed15k

    public var label: String {
        switch self {
        case .vma: "VMA"
        case .speed5k: "allure 5 km"
        case .speed10k: "allure 10 km"
        case .speed15k: "allure 15 km"
        }
    }
}

/// Intensité d'un bloc : un pourcentage **de la vitesse** de référence.
public struct Intensity: Sendable, Codable, Equatable {
    public var reference: IntensityReference
    public var percent: Double

    public init(reference: IntensityReference, percent: Double) {
        self.reference = reference
        self.percent = percent
    }

    /// « 95 % allure 15 km ».
    public var text: String {
        let value = percent == percent.rounded() ? String(Int(percent)) : String(percent)
        return "\(value) % \(reference.label)"
    }
}

/// Règle de durée d'un repos.
public enum RestRule: Sendable, Codable, Equatable {
    /// Repos = temps réellement mis sur le bloc précédent × `factor` (1 = « même temps que la course »).
    case proportional(factor: Double)
    /// Repos libre : l'athlète repart quand il veut.
    case manual
}

/// Records de course du coureur : base de calcul des allures cibles (le profil complet est saisi dans l'onglet Profil).
public struct RunnerProfile: Sendable, Codable, Equatable {
    /// VMA saisie directement (test de piste) : prioritaire sur le calcul depuis le 5 km.
    public var vmaKmh: Double?
    public var fiveKSeconds: TimeInterval?
    public var tenKSeconds: TimeInterval?
    public var fifteenKSeconds: TimeInterval?

    /// Un effort d'environ 23 min se tient à ~92 % de la VMA : estimation, pas une mesure.
    public static let fiveKEnduranceFactor = 0.92

    public init(vmaKmh: Double? = nil, fiveKSeconds: TimeInterval? = nil, tenKSeconds: TimeInterval? = nil, fifteenKSeconds: TimeInterval? = nil) {
        self.vmaKmh = vmaKmh
        self.fiveKSeconds = fiveKSeconds
        self.tenKSeconds = tenKSeconds
        self.fifteenKSeconds = fifteenKSeconds
    }

    /// VMA (km/h) : la valeur saisie, sinon estimée depuis le 5 km.
    public var vma: Double? {
        if let vmaKmh, vmaKmh > 0 { return vmaKmh }
        guard let fiveKSeconds, fiveKSeconds > 0 else { return nil }
        return (5 / (fiveKSeconds / 3600)) / Self.fiveKEnduranceFactor
    }

    /// Vitesse de référence en km/h (`nil` si le record correspondant n'est pas renseigné).
    public func referenceSpeed(_ reference: IntensityReference) -> Double? {
        switch reference {
        case .vma: return vma
        case .speed5k: return Self.speed(km: 5, seconds: fiveKSeconds)
        case .speed10k: return Self.speed(km: 10, seconds: tenKSeconds)
        case .speed15k: return Self.speed(km: 15, seconds: fifteenKSeconds)
        }
    }

    /// Vitesse cible en km/h.
    public func targetSpeed(for intensity: Intensity) -> Double? {
        guard intensity.percent > 0, let speed = referenceSpeed(intensity.reference) else { return nil }
        return speed * intensity.percent / 100
    }

    /// Allure cible en secondes par kilomètre.
    public func targetPace(for intensity: Intensity) -> TimeInterval? {
        targetSpeed(for: intensity).map { 3600 / $0 }
    }

    /// Durée pour parcourir `distanceMeters` à l'intensité demandée.
    public func duration(distanceMeters: Double, intensity: Intensity) -> TimeInterval? {
        guard distanceMeters > 0, let pace = targetPace(for: intensity) else { return nil }
        return distanceMeters / 1000 * pace
    }

    private static func speed(km: Double, seconds: TimeInterval?) -> Double? {
        guard let seconds, seconds > 0 else { return nil }
        return km / (seconds / 3600)
    }
}

public extension Step {
    /// Vrai pour un bloc qui se court à l'extérieur (le GPS a un sens) ; faux pour un rameur, un ski, un vélo, un carry…
    var isRunLike: Bool {
        let name = movement.lowercased()
        return ["run", "course", "footing", "jog", "trail", "marche", "walk", "sprint"].contains { name.contains($0) }
    }

    /// Distance en mètres si le bloc est une distance (m, km, mi).
    var distanceMeters: Double? {
        guard type == .distance, value > 0 else { return nil }
        switch unit {
        case "km": return value * 1000
        case "mi": return value * 1609.344
        default: return value
        }
    }

    /// Bloc de repos (étape de repos nommée, ou repos à règle).
    var isRest: Bool {
        if restRule != nil { return true }
        guard type == .time else { return false }
        let name = movement.lowercased()
        return name.hasPrefix("rest") || name.hasPrefix("repos")
    }
}

public extension Workout {
    /// Anomalies probables dans un tableau (faute de frappe) : un set dont la distance totale diffère des autres.
    /// Les sets sont les groupes de blocs séparés par un repos ; il en faut au moins 3 pour comparer.
    var consistencyWarnings: [String] {
        var warnings: [String] = []
        for part in parts {
            var totals: [Double] = []
            var current = 0.0
            var hasDistance = false
            for step in part.steps {
                if step.isRest {
                    if hasDistance { totals.append(current) }
                    current = 0; hasDistance = false
                } else if let meters = step.distanceMeters {
                    current += meters; hasDistance = true
                }
            }
            if hasDistance { totals.append(current) }
            guard totals.count >= 3 else { continue }
            let counts = Dictionary(totals.map { ($0.rounded(), 1) }, uniquingKeysWith: +)
            guard let mode = counts.max(by: { $0.value < $1.value }), mode.value >= 2, mode.value * 2 > totals.count else { continue }
            for (index, total) in totals.enumerated() where total.rounded() != mode.key {
                warnings.append("Set \(index + 1) : \(Int(total)) m au lieu de \(Int(mode.key)) m — vérifie le tableau.")
            }
        }
        return warnings
    }
}

public extension WorkoutPart {
    /// La partie répétée `times` fois, avec éventuellement un repos entre deux répétitions (« 4 × (5 × 200 m) »).
    func repeated(times: Int, restBetween: TimeInterval? = nil) -> [WorkoutPart] {
        guard times > 0 else { return [] }
        var result: [WorkoutPart] = []
        for index in 0..<times {
            var copy = self
            copy.id = UUID()
            copy.steps = steps.map { var step = $0; step.id = UUID(); return step }
            result.append(copy)
            if let restBetween, index < times - 1 { result.append(.rest(seconds: restBetween)) }
        }
        return result
    }
}
