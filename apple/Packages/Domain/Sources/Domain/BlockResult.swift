import Foundation

/// Un mouvement d'un bloc avec sa quantité prévue (reps, mètres ou calories) : sert aux totaux par mouvement.
public struct BlockItem: Sendable, Codable, Equatable {
    public var movement: String
    public var reps: Int?
    public var meters: Double?
    public var calories: Int?

    public init(movement: String, reps: Int? = nil, meters: Double? = nil, calories: Int? = nil) {
        self.movement = movement
        self.reps = reps
        self.meters = meters
        self.calories = calories
    }

    public init(step: Step) {
        self.movement = step.movement
        switch step.type {
        case .reps:
            if step.unit == "cal" { calories = Int(step.value) } else { reps = Int(step.value) }
        case .distance:
            meters = step.unit == "km" ? step.value * 1000 : step.value
        default:
            break
        }
    }
}

/// Total d'un mouvement sur toute la séance.
public struct MovementSummary: Sendable, Equatable, Identifiable {
    public var id: String { movement }
    public var movement: String
    public var occurrences: Int
    public var reps: Int?
    public var meters: Double?
    public var calories: Int?
    /// Temps passé : seulement pour les blocs qui ne contiennent que ce mouvement.
    public var duration: TimeInterval?
}

/// Un bloc réellement effectué pendant une séance (tous formats) : sert au récap « bloc par bloc »
/// et à mettre en avant la fréquence cardiaque du bloc touché.
/// `start` / `end` : secondes depuis le départ du chrono de la séance (toutes parties mises bout à bout).
public struct BlockResult: Sendable, Codable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    /// Partie de la séance (0 = première).
    public var partIndex: Int
    public var start: TimeInterval
    public var end: TimeInterval
    public var isRest: Bool
    public var items: [BlockItem]

    public init(id: UUID = UUID(), title: String, partIndex: Int = 0, start: TimeInterval, end: TimeInterval, isRest: Bool = false, items: [BlockItem] = []) {
        self.items = items
        self.id = id
        self.title = title
        self.partIndex = partIndex
        self.start = start
        self.end = end
        self.isRest = isRest
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        partIndex = try c.decode(Int.self, forKey: .partIndex)
        start = try c.decode(TimeInterval.self, forKey: .start)
        end = try c.decode(TimeInterval.self, forKey: .end)
        isRest = try c.decode(Bool.self, forKey: .isRest)
        items = try c.decodeIfPresent([BlockItem].self, forKey: .items) ?? []
    }

    public var duration: TimeInterval { max(0, end - start) }

    /// Plage de temps du bloc (pour la courbe de FC).
    public var range: ClosedRange<TimeInterval> { start...max(start, end) }
}

extension Array where Element == BlockResult {
    /// Totaux par mouvement (ordre d'apparition), repos exclus.
    public var movementSummaries: [MovementSummary] {
        var order: [String] = []
        var map: [String: MovementSummary] = [:]
        for block in self where !block.isRest {
            for item in block.items {
                if map[item.movement] == nil {
                    order.append(item.movement)
                    map[item.movement] = MovementSummary(movement: item.movement, occurrences: 0)
                }
                var m = map[item.movement]!
                m.occurrences += 1
                if let r = item.reps { m.reps = (m.reps ?? 0) + r }
                if let d = item.meters { m.meters = (m.meters ?? 0) + d }
                if let c = item.calories { m.calories = (m.calories ?? 0) + c }
                if block.items.count == 1 { m.duration = (m.duration ?? 0) + block.duration }
                map[item.movement] = m
            }
        }
        return order.compactMap { map[$0] }
    }
}

extension Array where Element == BlockResult {
    /// Plages de temps où le mouvement a été fait (pour les mettre en avant sur la courbe de FC).
    public func ranges(forMovement movement: String) -> [ClosedRange<TimeInterval>] {
        filter { !$0.isRest && $0.items.contains { $0.movement == movement } }.map(\.range)
    }
}
