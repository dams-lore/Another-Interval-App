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
        var lines = [workout.isOpenEnded
            ? "\(workout.name) — \(summary.scoreText)"
            : "\(workout.name) — \(summary.completedCount)/\(summary.totalSets) sets"]
        if let average = summary.averageTime { lines.append("Moyenne \(RunFormat.short(average))") }
        if summary.totalWorkTime > 0 { lines.append("Temps de travail \(RunFormat.short(summary.totalWorkTime))") }
        for total in summary.movementTotals(for: workout) {
            lines.append("\(total.movement) : " + MovementTotalText.parts(for: total).joined(separator: " · "))
        }
        for result in summary.results {
            let time = result.completionTime.map { RunFormat.short($0) } ?? "non fini"
            let splits = result.splits.map { "\($0.movement.lowercased()) \(RunFormat.short($0.duration))" + StepMetricsText.suffix(for: $0) }.joined(separator: " · ")
            lines.append("Set \(result.setIndex + 1) : \(time)" + (splits.isEmpty ? "" : " (\(splits))"))
        }
        return lines.joined(separator: "\n")
    }
}

/// Mesures d'une étape en texte court : « 12 cal · 210 W · 1:45/500m · 820 cal/h » (seulement celles qui existent).
public enum StepMetricsText {
    public static func parts(for split: StepSplit) -> [String] {
        var parts: [String] = []
        if let calories = split.calories { parts.append("\(calories) cal") }
        if let distance = split.distanceMeters { parts.append("\(Int(distance.rounded())) m") }
        if let watts = split.avgWatts { parts.append("\(watts) W") }
        if let pace = split.avgPaceSecondsPer500m { parts.append("\(TimeFormat.short(pace))/500m") }
        if let perHour = split.avgCaloriesPerHour { parts.append("\(perHour) cal/h") }
        return parts
    }

    /// Complément à ajouter après le temps de l'étape (vide si aucune mesure).
    public static func suffix(for split: StepSplit) -> String {
        let parts = parts(for: split)
        return parts.isEmpty ? "" : " (" + parts.joined(separator: ", ") + ")"
    }
}


/// Sous-total d'un mouvement en texte court : « 2:15 · 72 cal · 740 m · 1:31/500m moy. · 531 W moy. » ou « 2:03 · 90 reps ».
public enum MovementTotalText {
    public static func parts(for total: MovementTotal) -> [String] {
        var parts = [RunFormat.short(total.duration)]
        if let reps = total.reps { parts.append("\(reps) reps") }
        if let calories = total.calories { parts.append("\(calories) cal") }
        if let distance = total.distanceMeters { parts.append("\(Int(distance.rounded())) m") }
        if let pace = total.avgPaceSecondsPer500m { parts.append("\(TimeFormat.short(pace))/500m moy.") }
        if let watts = total.avgWatts { parts.append("\(watts) W moy.") }
        return parts
    }
}
