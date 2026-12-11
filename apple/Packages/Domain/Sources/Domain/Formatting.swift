import Foundation

/// Formatage du temps (« 4:13 »), partagé par tous les écrans.
public enum TimeFormat {
    /// Format court « m:ss ». `roundingUp` : arrondi à la seconde supérieure (temps restant).
    public static func short(_ seconds: TimeInterval, roundingUp: Bool = false) -> String {
        let total = Int(max(0, seconds).rounded(roundingUp ? .up : .down))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Texte d'une étape de séance (« 15 Burpees Over Row », « 20 cal Row », « 400 m Run »).
public enum StepFormat {
    public static func line(for step: Step, includeNotes: Bool = true) -> String {
        if let rule = step.restRule {
            switch rule {
            case .manual: return "\(step.movement) libre"
            case .proportional(let factor):
                return factor == 1 ? "\(step.movement) = temps de travail" : "\(step.movement) = temps de travail × \(number(factor))"
            }
        }
        var amount = number(step.value)
        switch (step.type, step.unit) {
        case (.reps, nil), (.reps, "reps"): break
        case (.reps, let unit?): amount += " \(unit)"
        case (_, let unit?): amount += " \(unit)"
        case (_, nil): break
        }
        var text = "\(amount) \(step.movement)"
        if let offset = step.startOffset, offset > 0 { text += " · dès \(TimeFormat.short(offset))" }
        if let intensity = step.intensity { text += " à \(intensity.text)" }
        if let weight = step.weight { text += " (\(number(weight)) kg)" }
        if includeNotes, let notes = step.notes, !notes.isEmpty { text += " — \(notes)" }
        return text
    }

    private static func number(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }
}

/// Description d'une séance pour la fiche de synthèse (avant le départ, après un import photo).
public extension Workout {
    /// Durée effective d'un intervalle « Every X » (60 s si non précisée).
    var effectiveInterval: TimeInterval {
        let value = intervalSeconds ?? 60
        return value > 0 ? value : 60
    }

    var setCount: Int {
        if isOpenEnded { return Workout.openEndedSetCap }
        return max(1, rounds ?? 1)
    }

    /// Nom court du format (« For Time », « AMRAP », « Intervals », « Every X »).
    var formatLabel: String {
        switch format {
        case .forTime: "For Time"
        case .amrap: "AMRAP"
        case .intervals: "Intervals"
        case .emom: "Every X"
        }
    }

    /// En-tête de la fiche : « EVERY 5:00 × 6 SETS », « AMRAP 12 MIN »…
    var recapHeader: String {
        switch format {
        case .emom:
            if isOpenEnded { return "EVERY \(TimeFormat.short(effectiveInterval)) · JUSQU'À L'ÉCHEC" }
            return "EVERY \(TimeFormat.short(effectiveInterval)) × \(setCount) SETS"
        case .amrap:
            return "AMRAP \(Int((capTime ?? 0) / 60)) MIN"
        case .forTime:
            var header = capTime.map { "FOR TIME · CAP \(Int($0 / 60)) MIN" } ?? "FOR TIME"
            if let rounds = steps.compactMap(\.repeatCount).max(), rounds > 1 { header += " · \(rounds) ROUNDS" }
            return header
        case .intervals:
            return "FRACTIONNÉ · \(setCount) TOURS"
        }
    }

    /// Explication du principe « Every X » (durée totale, repos, set non fini).
    var everyXExplanation: String {
        let interval = TimeFormat.short(effectiveInterval)
        if isOpenEnded {
            var text = "Un set part toutes les \(interval), tant que tu réussis. Le temps gagné est ton repos."
            if steps.contains(where: { ($0.progression ?? 0) != 0 }) { text += " Chaque set réussi ajoute de la charge." }
            return text + " Au premier set non fini, la séance s'arrête et ton score est calculé."
        }
        let total = TimeFormat.short(effectiveInterval * Double(setCount))
        return "Un set part toutes les \(interval), \(total) au total. Le temps gagné est ton repos. "
            + "Si un set n'est pas fini à \(interval), le suivant part quand même et le set est noté non fini."
    }

    /// Phrase de bas de fiche (uniquement pour « Every X »).
    var recapFootnote: String? { format == .emom ? everyXExplanation : nil }

    /// Une carte de récap par partie : « AMRAP 15 MIN », « REPOS 3 MIN », « AMRAP 15 MIN ».
    var recapSections: [RecapSection] {
        parts.indices.map { index in
            let part = parts[index]
            let single = singlePart(at: index)
            if part.isRest {
                let seconds = part.steps[0].value
                let label = seconds.truncatingRemainder(dividingBy: 60) == 0 ? "\(Int(seconds / 60)) MIN" : TimeFormat.short(seconds)
                return RecapSection(header: "REPOS \(label)", lines: [], footnote: nil)
            }
            return RecapSection(header: single.recapHeader, lines: single.recapLines, footnote: single.recapFootnote)
        }
    }

    /// Une ligne par étape, sans les remarques (affichées à part).
    var recapLines: [String] { steps.map { StepFormat.line(for: $0, includeNotes: false) } }
}

public struct RecapSection: Sendable, Equatable {
    public var header: String
    public var lines: [String]
    public var footnote: String?

    public init(header: String, lines: [String], footnote: String?) {
        self.header = header
        self.lines = lines
        self.footnote = footnote
    }
}
