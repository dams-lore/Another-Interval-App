import Foundation

/// Temps passé sur une étape d'un set (« row 0:53 »).
public struct StepSplit: Sendable, Codable, Equatable {
    public var stepIndex: Int
    public var movement: String
    public var duration: TimeInterval
    /// Mesures du rameur (facultatives : vides si le téléphone n'était pas relié à la machine).
    public var calories: Int?
    public var distanceMeters: Double?
    public var avgWatts: Int?
    public var avgPaceSecondsPer500m: Double?
    public var avgCaloriesPerHour: Int?

    public init(stepIndex: Int, movement: String, duration: TimeInterval, metrics: StepMetrics? = nil) {
        self.stepIndex = stepIndex
        self.movement = movement
        self.duration = duration
        calories = metrics?.calories
        distanceMeters = metrics?.distanceMeters
        avgWatts = metrics?.avgWatts
        avgPaceSecondsPer500m = metrics?.avgPaceSecondsPer500m
        avgCaloriesPerHour = metrics?.avgCaloriesPerHour
    }
}

/// Ce qui a été fait d'une étape non finie à temps (« 20 cal sur 44 »).
public struct PartialScore: Sendable, Codable, Equatable {
    public var movement: String
    public var done: Double
    public var target: Double
    public var unit: String?

    public init(movement: String, done: Double, target: Double, unit: String? = nil) {
        self.movement = movement
        self.done = done
        self.target = target
        self.unit = unit
    }

    /// « 20 cal Row » / « 12 Burpees ».
    public var text: String {
        let amount = done == done.rounded() ? String(Int(done)) : String(done)
        let suffix = (unit == nil || unit == "reps") ? "" : " \(unit!)"
        return "\(amount)\(suffix) \(movement)"
    }
}

/// Résultat d'un set (un intervalle). `completionTime == nil` : set non fini à la fin de l'intervalle.
public struct SetResult: Sendable, Codable, Equatable, Identifiable {
    public var setIndex: Int
    public var splits: [StepSplit]
    public var completionTime: TimeInterval?
    public var interval: TimeInterval
    /// Avancement de l'étape qui n'a pas été finie dans le temps (score exact), si l'athlète l'a indiqué.
    public var partial: PartialScore?

    public var id: Int { setIndex }
    public var isCompleted: Bool { completionTime != nil }

    /// Repos = temps gagné sur l'intervalle.
    public var rest: TimeInterval? { completionTime.map { max(0, interval - $0) } }

    public init(setIndex: Int, splits: [StepSplit] = [], completionTime: TimeInterval?, interval: TimeInterval, partial: PartialScore? = nil) {
        self.partial = partial
        self.setIndex = setIndex
        self.splits = splits
        self.completionTime = completionTime
        self.interval = interval
    }
}

/// Statistiques de fin de séance (règles métier pures).
public struct EveryXSummary: Sendable, Equatable {
    public let results: [SetResult]
    public let totalSets: Int

    public init(results: [SetResult], totalSets: Int) {
        self.results = results
        self.totalSets = totalSets
    }

    private var times: [TimeInterval] { results.compactMap(\.completionTime) }

    /// Plages de temps (depuis le départ) où le mouvement a été fait : chaque set démarre à `setIndex × intervalle`,
    /// les étapes s'enchaînent dans l'ordre.
    public func ranges(forMovement movement: String) -> [ClosedRange<TimeInterval>] {
        var out: [ClosedRange<TimeInterval>] = []
        for result in results {
            var t = Double(result.setIndex) * result.interval
            for split in result.splits {
                if split.movement == movement { out.append(t...(t + split.duration)) }
                t += split.duration
            }
        }
        return out
    }

    public var completedCount: Int { times.count }

    /// Score d'un Every X jusqu'à l'échec : « 5 sets + 40 cal Row » (sets finis + avancement du set raté si connu).
    public var scoreText: String {
        let base = "\(completedCount) set\(completedCount > 1 ? "s" : "")"
        guard let partial = results.first(where: { !$0.isCompleted && $0.partial != nil })?.partial else { return base }
        return "\(base) + \(partial.text)"
    }
    public var averageTime: TimeInterval? { times.isEmpty ? nil : times.reduce(0, +) / Double(times.count) }
    public var bestTime: TimeInterval? { times.min() }
    public var worstTime: TimeInterval? { times.max() }

    /// Écart entre le pire et le meilleur set.
    public var spread: TimeInterval? {
        guard let best = bestTime, let worst = worstTime else { return nil }
        return worst - best
    }
}

/// Sous-total d'un mouvement sur toute la séance (« row : 6 × … = 2:15, 72 cal, allure moyenne 1:31/500m »).
public struct MovementTotal: Sendable, Equatable, Identifiable {
    public let movement: String
    /// Machine Concept2 désignée par le nom du mouvement (rameur, ski, vélo), sinon `nil`.
    public let machine: ErgMachine?
    /// Nombre d'étapes réalisées pour ce mouvement (tous sets confondus).
    public let occurrences: Int
    /// Temps passé sur ce mouvement.
    public let duration: TimeInterval
    /// Total de répétitions (étapes en reps, hors calories) ; `nil` si le mouvement n'est pas compté en reps.
    public let reps: Int?
    /// Calories mesurées par le rameur, ou à défaut l'objectif des étapes en calories.
    public let calories: Int?
    public let distanceMeters: Double?
    /// Allure moyenne par 500 m (pondérée par la distance) et puissance moyenne (pondérée par le temps).
    public let avgPaceSecondsPer500m: Double?
    public let avgWatts: Int?

    public var id: String { movement }
}

extension EveryXSummary {
    /// Temps total passé à travailler (somme des étapes réalisées, repos exclu).
    public var totalWorkTime: TimeInterval {
        results.flatMap(\.splits).reduce(0) { $0 + $1.duration }
    }

    /// Sous-totaux par mouvement, dans l'ordre de la séance.
    public func movementTotals(for workout: Workout) -> [MovementTotal] {
        let splits = results.sorted { $0.setIndex < $1.setIndex }.flatMap(\.splits)
        var order: [String] = []
        for step in workout.steps where !order.contains(step.movement) { order.append(step.movement) }
        for split in splits where !order.contains(split.movement) { order.append(split.movement) }

        return order.compactMap { name in
            let own = splits.filter { $0.movement == name }
            guard !own.isEmpty else { return nil }

            var reps = 0, hasReps = false
            var targetCalories = 0, hasTargetCalories = false
            var measurable = false   // étape en calories, distance ou temps : « Burpees Over Row » n'est pas une étape de machine
            for split in own {
                guard workout.steps.indices.contains(split.stepIndex) else { continue }
                let step = workout.steps[split.stepIndex]
                guard step.movement == name else { continue }
                if step.unit == "cal" || step.type == .distance || step.type == .time { measurable = true }
                if step.type == .reps, step.unit == "cal" {
                    targetCalories += Int(step.value); hasTargetCalories = true
                } else if step.type == .reps {
                    reps += Int(step.value); hasReps = true
                }
            }

            let measuredCalories = own.compactMap(\.calories)
            let calories: Int? = !measuredCalories.isEmpty ? measuredCalories.reduce(0, +) : (hasTargetCalories ? targetCalories : nil)
            let distances = own.compactMap(\.distanceMeters)

            var paceWeight = 0.0, paceSum = 0.0
            var wattWeight = 0.0, wattSum = 0.0
            for split in own {
                if let pace = split.avgPaceSecondsPer500m, let distance = split.distanceMeters, distance > 0 {
                    paceSum += pace * distance; paceWeight += distance
                }
                if let watts = split.avgWatts, split.duration > 0 {
                    wattSum += Double(watts) * split.duration; wattWeight += split.duration
                }
            }

            return MovementTotal(
                movement: name,
                machine: measurable ? ErgMachine.machine(forMovement: name) : nil,
                occurrences: own.count,
                duration: own.reduce(0) { $0 + $1.duration },
                reps: hasReps ? reps : nil,
                calories: calories,
                distanceMeters: distances.isEmpty ? nil : distances.reduce(0, +),
                avgPaceSecondsPer500m: paceWeight > 0 ? paceSum / paceWeight : nil,
                avgWatts: wattWeight > 0 ? Int((wattSum / wattWeight).rounded()) : nil
            )
        }
    }
}
