import Foundation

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

    public init(id: UUID = UUID(), title: String, partIndex: Int = 0, start: TimeInterval, end: TimeInterval, isRest: Bool = false) {
        self.id = id
        self.title = title
        self.partIndex = partIndex
        self.start = start
        self.end = end
        self.isRest = isRest
    }

    public var duration: TimeInterval { max(0, end - start) }

    /// Plage de temps du bloc (pour la courbe de FC).
    public var range: ClosedRange<TimeInterval> { start...max(start, end) }
}
