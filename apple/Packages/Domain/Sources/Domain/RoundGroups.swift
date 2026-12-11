import Foundation

/// Une étape « dépliée » d'une séance à rounds : l'étape d'origine, son round (« 3 / 10 ») et le bloc d'historique auquel elle appartient.
public struct ExpandedStep: Sendable, Equatable {
    public let stepIndex: Int
    /// Round en cours (1-based) et nombre de rounds, `nil` pour une étape hors groupe (départ, arrivée).
    public let round: Int?
    public let roundCount: Int?
    /// Un bloc par étape hors groupe et par round de groupe (c'est ce que le récap liste).
    public let blockKey: Int
    /// Dernière étape de son round (ou étape hors groupe).
    public let isLastOfRound: Bool

    public init(stepIndex: Int, round: Int?, roundCount: Int?, blockKey: Int, isLastOfRound: Bool) {
        self.stepIndex = stepIndex
        self.round = round
        self.roundCount = roundCount
        self.blockKey = blockKey
        self.isLastOfRound = isLastOfRound
    }
}

public extension Workout {
    /// Vrai si une étape est répétée (`repeatCount` > 1).
    var hasRepeatGroups: Bool { steps.contains { ($0.repeatCount ?? 1) > 1 } }

    /// Les étapes dans l'ordre où l'athlète les fait : un groupe d'étapes consécutives de même `repeatCount` est répété N fois.
    var expandedSteps: [ExpandedStep] {
        var out: [ExpandedStep] = []
        var key = 0
        var index = 0
        while index < steps.count {
            let count = steps[index].repeatCount ?? 1
            guard count > 1 else {
                out.append(ExpandedStep(stepIndex: index, round: nil, roundCount: nil, blockKey: key, isLastOfRound: true))
                key += 1
                index += 1
                continue
            }
            var end = index
            while end + 1 < steps.count, steps[end + 1].repeatCount == count { end += 1 }
            for round in 1...count {
                for step in index...end {
                    out.append(ExpandedStep(stepIndex: step, round: round, roundCount: count, blockKey: key, isLastOfRound: step == end))
                }
                key += 1
            }
            index = end + 1
        }
        return out
    }
}

/// « You go, I go » : les rounds s'alternent. Round 1, 3, 5… = toi ; 2, 4, 6… = le partenaire.
public struct PartnerTurn: Sendable, Equatable {
    public let isMine: Bool
    /// Numéro de ce tour parmi ceux de la même personne (1-based) et nombre total de ses tours.
    public let ordinal: Int
    public let total: Int

    public init(round: Int, roundCount: Int) {
        isMine = round % 2 == 1
        ordinal = isMine ? (round + 1) / 2 : round / 2
        total = isMine ? (roundCount + 1) / 2 : roundCount / 2
    }

    public var label: String { "\(isMine ? "À TOI" : "PARTENAIRE") \(ordinal)/\(total)" }
}
