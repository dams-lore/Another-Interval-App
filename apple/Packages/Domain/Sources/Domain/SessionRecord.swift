import Foundation

/// Une séance réellement effectuée (historique). Contient une copie figée de la séance :
/// l'historique ne change pas si la séance est modifiée ensuite.
public struct SessionRecord: Sendable, Codable, Equatable, Identifiable {
    public var id: UUID
    public var workout: Workout
    public var startedAt: Date
    public var duration: TimeInterval
    public var roundsCompleted: Int
    /// Résultats set par set (séances « Every X × N ») ; vide pour les autres formats.
    public var setResults: [SetResult]
    /// Fréquence cardiaque pendant la séance (vide si aucun capteur n'était connecté).
    public var hrSamples: [HRSample]
    /// Blocs effectués, dans l'ordre (vide pour les anciennes séances et les Every X, qui ont `setResults`).
    public var blockResults: [BlockResult]

    public init(
        id: UUID = UUID(),
        workout: Workout,
        startedAt: Date,
        duration: TimeInterval,
        roundsCompleted: Int = 0,
        setResults: [SetResult] = [],
        hrSamples: [HRSample] = [],
        blockResults: [BlockResult] = []
    ) {
        self.id = id
        self.workout = workout
        self.startedAt = startedAt
        self.duration = duration
        self.roundsCompleted = roundsCompleted
        self.setResults = setResults
        self.hrSamples = hrSamples
        self.blockResults = blockResults
    }

    private enum CodingKeys: String, CodingKey {
        case id, workout, startedAt, duration, roundsCompleted, setResults, hrSamples, blockResults
    }

    /// Les anciennes sessions (sans FC) restent lisibles : les champs ajoutés plus tard sont facultatifs.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        workout = try container.decode(Workout.self, forKey: .workout)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        duration = try container.decode(TimeInterval.self, forKey: .duration)
        roundsCompleted = try container.decodeIfPresent(Int.self, forKey: .roundsCompleted) ?? 0
        setResults = try container.decodeIfPresent([SetResult].self, forKey: .setResults) ?? []
        hrSamples = try container.decodeIfPresent([HRSample].self, forKey: .hrSamples) ?? []
        blockResults = try container.decodeIfPresent([BlockResult].self, forKey: .blockResults) ?? []
    }

    public var completedSets: Int { setResults.filter(\.isCompleted).count }

    /// Statistiques set par set, si la séance en a.
    public var summary: EveryXSummary? {
        guard !setResults.isEmpty else { return nil }
        return EveryXSummary(results: setResults, totalSets: max(workout.rounds ?? 0, setResults.count))
    }
}
