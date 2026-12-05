import Foundation
import Observation
import Domain

/// Une ligne réglable de l'écran avant départ (durée, nombre de tours…).
public struct SetupRow: Sendable, Equatable, Identifiable {
    public enum Kind: Sendable, Equatable { case duration, rounds }
    public var partIndex: Int
    public var kind: Kind
    public var title: String
    public var value: String
    public var id: String { "\(partIndex)-\(kind)" }
}

/// Écran « avant départ » commun à tous les formats (hors Every X, qui a le même rendu via son propre ViewModel) :
/// titre modifiable, valeurs réglables, récap par partie, « Départ dans ».
@MainActor @Observable
public final class WorkoutSetupViewModel {
    public private(set) var workout: Workout
    public var countdown: TimeInterval = 10

    public init(workout: Workout) {
        self.workout = workout
    }

    public func rename(_ name: String) { workout.name = name }

    /// Séance prête à être enregistrée / lancée (titre nettoyé, `nil` si le titre est vide).
    public var readyWorkout: Workout? {
        let trimmed = workout.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var copy = workout
        copy.name = trimmed
        return copy
    }

    public var sections: [RecapSection] { workout.recapSections }

    /// Remarques d'un bloc (ex. « H/F : 12/10 »), à afficher sous la ligne.
    public func note(part: Int, step: Int) -> String? {
        let parts = workout.parts
        guard parts.indices.contains(part), parts[part].steps.indices.contains(step) else { return nil }
        let note = parts[part].steps[step].notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (note?.isEmpty ?? true) ? nil : note
    }

    // MARK: - Valeurs réglables

    public var rows: [SetupRow] {
        let parts = workout.parts
        var rows: [SetupRow] = []
        for (index, part) in parts.enumerated() where !part.isRest {
            let prefix = parts.count > 1 ? "Partie \(index + 1) · " : ""
            switch part.format {
            case .amrap:
                rows.append(SetupRow(partIndex: index, kind: .duration, title: prefix + "Durée", value: TimeFormat.short(part.capTime ?? 0)))
            case .forTime:
                if let cap = part.capTime {
                    rows.append(SetupRow(partIndex: index, kind: .duration, title: prefix + "Time cap", value: TimeFormat.short(cap)))
                }
            case .intervals:
                rows.append(SetupRow(partIndex: index, kind: .rounds, title: prefix + "Tours", value: "\(part.rounds ?? 1)"))
            case .emom:
                rows.append(SetupRow(partIndex: index, kind: .rounds, title: prefix + "Sets", value: "\(part.rounds ?? 1)"))
            }
        }
        return rows
    }

    public func adjust(_ row: SetupRow, by direction: Int) {
        switch row.kind {
        case .duration:
            mutate(part: row.partIndex) { $0.capTime = min(3600, max(60, ($0.capTime ?? 0) + Double(direction) * 60)) }
        case .rounds:
            mutate(part: row.partIndex) { $0.rounds = min(50, max(1, ($0.rounds ?? 1) + direction)) }
        }
    }

    private func mutate(part index: Int, _ change: (inout WorkoutPart) -> Void) {
        var all = workout.parts
        guard all.indices.contains(index) else { return }
        change(&all[index])
        let first = all[0]
        workout.format = first.format
        workout.steps = first.steps
        workout.capTime = first.capTime
        workout.rounds = first.rounds
        workout.intervalSeconds = first.intervalSeconds
        workout.followingParts = Array(all.dropFirst())
    }
}
