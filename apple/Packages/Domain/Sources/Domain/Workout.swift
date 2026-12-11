import Foundation

public enum WorkoutSource: String, Sendable, Codable, Equatable {
    case manual
    case photoImport
}

/// Une partie d'une séance composite (ex. « AMRAP 15' », puis « Repos 3' », puis « AMRAP 15' »).
public struct WorkoutPart: Sendable, Codable, Equatable, Identifiable {
    public var id: UUID
    public var title: String?
    public var format: WorkoutFormat
    public var steps: [Step]
    public var capTime: TimeInterval?
    public var rounds: Int?
    public var intervalSeconds: TimeInterval?

    public init(
        id: UUID = UUID(),
        title: String? = nil,
        format: WorkoutFormat,
        steps: [Step] = [],
        capTime: TimeInterval? = nil,
        rounds: Int? = nil,
        intervalSeconds: TimeInterval? = nil
    ) {
        self.id = id
        self.title = title
        self.format = format
        self.steps = steps
        self.capTime = capTime
        self.rounds = rounds
        self.intervalSeconds = intervalSeconds
    }

    /// Partie de repos pur (un seul bloc chronométré).
    public static func rest(seconds: TimeInterval) -> WorkoutPart {
        WorkoutPart(
            title: "Repos",
            format: .intervals,
            steps: [Step(type: .time, movement: "Repos", value: seconds, unit: "s")],
            rounds: 1
        )
    }

    public var isRest: Bool {
        guard format == .intervals, steps.count == 1, steps[0].type == .time else { return false }
        let name = steps[0].movement.lowercased()
        return name.hasPrefix("rest") || name.hasPrefix("repos")
    }
}

/// Un niveau de la même séance (« RX », « Inter + », « Inter ») : mêmes mouvements, valeurs et parfois structure différentes.
public struct WorkoutVariant: Sendable, Codable, Equatable, Identifiable {
    public var id: UUID
    public var label: String
    public var format: WorkoutFormat
    public var steps: [Step]
    public var capTime: TimeInterval?
    public var rounds: Int?
    public var intervalSeconds: TimeInterval?
    public var followingParts: [WorkoutPart]

    public init(
        id: UUID = UUID(),
        label: String,
        format: WorkoutFormat,
        steps: [Step],
        capTime: TimeInterval? = nil,
        rounds: Int? = nil,
        intervalSeconds: TimeInterval? = nil,
        followingParts: [WorkoutPart] = []
    ) {
        self.id = id
        self.label = label
        self.format = format
        self.steps = steps
        self.capTime = capTime
        self.rounds = rounds
        self.intervalSeconds = intervalSeconds
        self.followingParts = followingParts
    }
}

/// Modèle de séance. `id` généré côté client (requis par la sync).
public struct Workout: Sendable, Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var format: WorkoutFormat
    public var sport: String?
    public var steps: [Step]
    public var capTime: TimeInterval?
    public var rounds: Int?
    /// Durée de chaque intervalle pour « Every X × N » / EMOM (60 s si absent).
    public var intervalSeconds: TimeInterval?
    /// Parties suivantes d'une séance composite. Le format, les blocs et le cap de la séance décrivent la
    /// **première** partie : une séance simple n'a donc aucune partie suivante (anciennes séances inchangées).
    public var followingParts: [WorkoutPart]
    /// Niveaux proposés par la séance (RX, Inter +…). Vide pour une séance sans variante ; sinon les champs ci-dessus
    /// reprennent le niveau choisi (`variantIndex`).
    public var variants: [WorkoutVariant]
    public var variantIndex: Int?
    /// « You go, I go » : les rounds s'alternent entre deux athlètes (écrit explicitement sur la séance).
    public var partnerMode: Bool?
    public var source: WorkoutSource
    public var createdAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID = UUID(),
        name: String,
        format: WorkoutFormat,
        sport: String? = nil,
        steps: [Step] = [],
        capTime: TimeInterval? = nil,
        rounds: Int? = nil,
        intervalSeconds: TimeInterval? = nil,
        followingParts: [WorkoutPart] = [],
        variants: [WorkoutVariant] = [],
        variantIndex: Int? = nil,
        partnerMode: Bool? = nil,
        source: WorkoutSource = .manual,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.format = format
        self.sport = sport
        self.steps = steps
        self.capTime = capTime
        self.rounds = rounds
        self.intervalSeconds = intervalSeconds
        self.followingParts = followingParts
        self.variants = variants
        self.variantIndex = variantIndex
        self.partnerMode = partnerMode
        self.source = source
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        format = try c.decode(WorkoutFormat.self, forKey: .format)
        sport = try c.decodeIfPresent(String.self, forKey: .sport)
        steps = try c.decode([Step].self, forKey: .steps)
        capTime = try c.decodeIfPresent(TimeInterval.self, forKey: .capTime)
        rounds = try c.decodeIfPresent(Int.self, forKey: .rounds)
        intervalSeconds = try c.decodeIfPresent(TimeInterval.self, forKey: .intervalSeconds)
        followingParts = try c.decodeIfPresent([WorkoutPart].self, forKey: .followingParts) ?? []
        variants = try c.decodeIfPresent([WorkoutVariant].self, forKey: .variants) ?? []
        variantIndex = try c.decodeIfPresent(Int.self, forKey: .variantIndex)
        partnerMode = try c.decodeIfPresent(Bool.self, forKey: .partnerMode)
        source = try c.decode(WorkoutSource.self, forKey: .source)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
        deletedAt = try c.decodeIfPresent(Date.self, forKey: .deletedAt)
    }

    /// Toutes les parties dans l'ordre (la première = les champs de la séance).
    public var parts: [WorkoutPart] {
        [WorkoutPart(id: id, title: nil, format: format, steps: steps, capTime: capTime, rounds: rounds, intervalSeconds: intervalSeconds)]
            + followingParts
    }

    public var isMultiPart: Bool { !followingParts.isEmpty }

    /// Vrai si le texte annonce explicitement un relais à deux (« You go, I go »).
    public static func announcesPartnerWork(_ text: String) -> Bool {
        let lowered = text.lowercased().replacingOccurrences(of: "’", with: "'")
        return lowered.contains("you go") && lowered.contains("i go")
    }

    /// Remplace toutes les parties (la première redevient les champs de la séance). Les niveaux sont retirés :
    /// la séance modifiée devient celle que l'athlète a corrigée.
    public func replacingParts(_ newParts: [WorkoutPart]) -> Workout {
        guard let first = newParts.first else { return self }
        var copy = self
        copy.format = first.format
        copy.steps = first.steps
        copy.capTime = first.capTime
        copy.rounds = first.rounds
        copy.intervalSeconds = first.intervalSeconds
        copy.followingParts = Array(newParts.dropFirst())
        copy.variants = []
        copy.variantIndex = nil
        copy.updatedAt = Date()
        return copy
    }

    public var hasVariants: Bool { variants.count > 1 }

    /// Niveau actuellement appliqué (0 par défaut).
    public var selectedVariant: Int { min(max(variantIndex ?? 0, 0), max(0, variants.count - 1)) }

    /// La séance avec le niveau `index` appliqué (format, blocs, cap, sets, intervalle, parties suivantes).
    public func selectingVariant(at index: Int) -> Workout {
        guard variants.indices.contains(index) else { return self }
        let variant = variants[index]
        var copy = self
        copy.format = variant.format
        copy.steps = variant.steps
        copy.capTime = variant.capTime
        copy.rounds = variant.rounds
        copy.intervalSeconds = variant.intervalSeconds
        copy.followingParts = variant.followingParts
        copy.variantIndex = index
        return copy
    }

    /// Every X sans nombre de sets : on enchaîne jusqu'au premier set non fini.
    public var isOpenEnded: Bool { format == .emom && rounds == nil }

    /// Plafond de sécurité pour un Every X sans limite.
    public static let openEndedSetCap = 30

    /// Vrai si une étape a une fenêtre, une progression ou un départ alternatif.
    public var isProgressive: Bool { steps.contains { $0.isProgressive || $0.startOffset != nil } }

    /// La séance réduite à une seule partie (pour la faire tourner par le moteur existant).
    public func singlePart(at index: Int) -> Workout {
        let all = parts
        guard all.indices.contains(index) else { return self }
        let part = all[index]
        var copy = self
        copy.format = part.format
        copy.steps = part.steps
        copy.capTime = part.capTime
        copy.rounds = part.rounds
        copy.intervalSeconds = part.intervalSeconds
        copy.followingParts = []
        if let title = part.title, index > 0 { copy.name = title }
        return copy
    }

    /// Règles de validité d'une séance avant de pouvoir la lancer.
    public func validate() throws {
        if name.trimmingCharacters(in: .whitespaces).isEmpty {
            throw DomainError.validation("Le nom de la séance est vide.")
        }
        if steps.isEmpty {
            throw DomainError.validation("La séance n'a aucun bloc.")
        }
        for index in followingParts.indices {
            try singlePart(at: index + 1).validate()
        }
        switch format {
        case .forTime:
            break
        case .amrap:
            guard let capTime, capTime > 0 else {
                throw DomainError.validation("Un AMRAP demande une durée (time cap) positive.")
            }
        case .emom:
            // Sans nombre de sets (`rounds == nil`) : « le plus longtemps possible », arrêt au premier set raté.
            if let rounds, rounds <= 0 {
                throw DomainError.validation("Un EMOM demande un nombre de sets positif.")
            }
        case .intervals:
            // Blocs chronométrés (travail / repos) ou manuels (reps, distance) : tout est accepté.
            break
        }
    }
}
