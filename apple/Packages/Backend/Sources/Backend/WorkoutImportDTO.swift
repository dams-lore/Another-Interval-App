import Foundation

/// Réponse JSON de l'IA pour une séance (même structure que l'app Expo).
public struct WorkoutImportDTO: Codable, Sendable, Equatable {
    public struct StepDTO: Codable, Sendable, Equatable {
        public var type: String
        public var movement: String
        public var value: Double
        public var unit: String?
        public var weight: Double?
        public var notes: String?
        /// Intensité en % d'une référence : « vma », « speed5k », « speed10k », « speed15k ».
        public var intensityReference: String?
        public var intensityPercent: Double?
        /// Repos égal au temps de travail précédent × ce facteur (1 = même temps).
        public var restFactor: Double?
        /// Every X : seconde de l'intervalle où l'étape démarre (minutes 4-5 → 180).
        public var startSeconds: Double?
        /// Every X : valeur ajoutée à chaque set terminé.
        public var progression: Double?
        /// Every X : valeur de départ alternative (ex. 30 au lieu de 42).
        public var altValue: Double?
        /// For Time : N si l'étape fait partie d'un groupe de rounds répété N fois (« ×10 »).
        public var repeatCount: Double?

        enum CodingKeys: String, CodingKey {
            case type, movement, value, unit, weight, notes
            case intensityReference = "intensity_reference"
            case intensityPercent = "intensity_percent"
            case restFactor = "rest_factor"
            case startSeconds = "start_seconds"
            case progression
            case altValue = "alt_value"
            case repeatCount = "repeat_count"
        }

        public init(type: String, movement: String, value: Double, unit: String? = nil, weight: Double? = nil, notes: String? = nil, intensityReference: String? = nil, intensityPercent: Double? = nil, restFactor: Double? = nil, startSeconds: Double? = nil, progression: Double? = nil, altValue: Double? = nil, repeatCount: Double? = nil) {
            self.repeatCount = repeatCount
            self.startSeconds = startSeconds
            self.progression = progression
            self.altValue = altValue
            self.intensityReference = intensityReference
            self.intensityPercent = intensityPercent
            self.restFactor = restFactor
            self.type = type
            self.movement = movement
            self.value = value
            self.unit = unit
            self.weight = weight
            self.notes = notes
        }
    }

    /// Une partie d'une séance composite (« AMRAP 15' », « Repos 3' », …).
    public struct PartDTO: Codable, Sendable, Equatable {
        public var title: String?
        public var format: String
        public var capTime: Double?
        public var rounds: Double?
        public var intervalSeconds: Double?
        public var steps: [StepDTO]

        enum CodingKeys: String, CodingKey {
            case title, format, rounds, steps
            case capTime = "cap_time"
            case intervalSeconds = "interval_seconds"
        }

        public init(title: String? = nil, format: String, capTime: Double? = nil, rounds: Double? = nil, intervalSeconds: Double? = nil, steps: [StepDTO]) {
            self.title = title
            self.format = format
            self.capTime = capTime
            self.rounds = rounds
            self.intervalSeconds = intervalSeconds
            self.steps = steps
        }
    }

    /// Un niveau de la séance (« RX », « Inter + »…) avec ses propres parties.
    public struct VariantDTO: Codable, Sendable, Equatable {
        public var label: String
        public var parts: [PartDTO]

        public init(label: String, parts: [PartDTO]) {
            self.label = label
            self.parts = parts
        }
    }

    public var name: String?
    public var format: String
    public var capTime: Double?
    public var rounds: Double?
    public var intervalSeconds: Double?
    public var steps: [StepDTO]
    /// Séance composite : si présent et non vide, remplace les champs « à plat » ci-dessus.
    public var parts: [PartDTO]?
    /// Niveaux de la séance (RX, Inter +, Inter…) : si présents (≥ 2), chacun remplace `parts`.
    public var variants: [VariantDTO]?

    enum CodingKeys: String, CodingKey {
        case name, format, rounds, steps, parts, variants
        case capTime = "cap_time"
        case intervalSeconds = "interval_seconds"
    }

    /// Tolérant : une réponse « en parties » n'a pas de `format` / `steps` à plat.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        format = try c.decodeIfPresent(String.self, forKey: .format) ?? ""
        capTime = try c.decodeIfPresent(Double.self, forKey: .capTime)
        rounds = try c.decodeIfPresent(Double.self, forKey: .rounds)
        intervalSeconds = try c.decodeIfPresent(Double.self, forKey: .intervalSeconds)
        steps = try c.decodeIfPresent([StepDTO].self, forKey: .steps) ?? []
        parts = try c.decodeIfPresent([PartDTO].self, forKey: .parts)
        variants = try c.decodeIfPresent([VariantDTO].self, forKey: .variants)
    }

    public init(name: String? = nil, format: String, capTime: Double? = nil, rounds: Double? = nil, intervalSeconds: Double? = nil, steps: [StepDTO], parts: [PartDTO]? = nil, variants: [VariantDTO]? = nil) {
        self.variants = variants
        self.parts = parts
        self.name = name
        self.format = format
        self.capTime = capTime
        self.rounds = rounds
        self.intervalSeconds = intervalSeconds
        self.steps = steps
    }
}
