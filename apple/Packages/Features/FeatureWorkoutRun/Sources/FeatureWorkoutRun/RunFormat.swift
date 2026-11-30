import Foundation
import Domain

/// Formatage des chronos (pur, testé).
public enum RunFormat {
    /// Temps écoulé : arrondi à la seconde inférieure (« 01:22 »).
    public static func elapsed(_ seconds: TimeInterval) -> String {
        format(Int(max(0, seconds).rounded(.down)))
    }

    /// Temps restant : arrondi à la seconde supérieure, pour ne jamais afficher 00:00 avant la fin.
    public static func remaining(_ seconds: TimeInterval) -> String {
        format(Int(max(0, seconds).rounded(.up)))
    }

    /// Format court « m:ss » (« 4:13 »), utilisé dans le parcours Every X.
    public static func short(_ seconds: TimeInterval, roundingUp: Bool = false) -> String {
        TimeFormat.short(seconds, roundingUp: roundingUp)
    }

    private static func format(_ total: Int) -> String {
        let minutes = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", minutes, secs)
    }
}

/// Texte du résultat d'une séance Every X (copie / partage), utilisable aussi depuis l'historique.
public enum ResultText {
    public static func share(workout: Workout, summary: EveryXSummary) -> String {
        var lines = ["\(workout.name) — \(summary.completedCount)/\(summary.totalSets) sets"]
        if let average = summary.averageTime { lines.append("Moyenne \(RunFormat.short(average))") }
        for result in summary.results {
            let time = result.completionTime.map { RunFormat.short($0) } ?? "non fini"
            let splits = result.splits.map { "\($0.movement.lowercased()) \(RunFormat.short($0.duration))" }.joined(separator: " · ")
            lines.append("Set \(result.setIndex + 1) : \(time)" + (splits.isEmpty ? "" : " (\(splits))"))
        }
        return lines.joined(separator: "\n")
    }
}
