import Foundation

/// Zones de fréquence cardiaque (seuils fixes en bpm, en attendant une FC max personnelle dans le profil).
public enum HeartRateZone: Int, CaseIterable, Sendable, Comparable {
    case zone1 = 1, zone2, zone3, zone4, zone5

    public static func < (lhs: HeartRateZone, rhs: HeartRateZone) -> Bool { lhs.rawValue < rhs.rawValue }

    public static func zone(for bpm: Int) -> HeartRateZone {
        switch bpm {
        case ..<130: .zone1
        case 130..<145: .zone2
        case 145..<158: .zone3
        case 158..<170: .zone4
        default: .zone5
        }
    }

    public var title: String { "Zone \(rawValue)" }

    public var rangeText: String {
        switch self {
        case .zone1: "-130 bpm"
        case .zone2: "130–144 bpm"
        case .zone3: "145–157 bpm"
        case .zone4: "158–169 bpm"
        case .zone5: "170+ bpm"
        }
    }
}

public enum HeartRateZones {
    /// Temps passé dans chaque zone. Chaque mesure compte jusqu'à la suivante (au plus 5 s : un trou de capteur n'est pas du temps en zone) ; la dernière compte 1 s.
    public static func seconds(in samples: [HRSample]) -> [HeartRateZone: TimeInterval] {
        var result: [HeartRateZone: TimeInterval] = [:]
        let sorted = samples.sorted { $0.t < $1.t }
        for (index, sample) in sorted.enumerated() {
            let next = index + 1 < sorted.count ? sorted[index + 1].t : sample.t + 1
            let seconds = min(max(0, next - sample.t), 5)
            result[HeartRateZone.zone(for: sample.bpm), default: 0] += seconds
        }
        return result
    }
}
