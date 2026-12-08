import Foundation
import Observation
import Domain

/// Enchaîne les parties d'une séance composite (AMRAP → repos → AMRAP) avec les écrans de séance existants.
/// Une seule `SessionRecord` est produite à la fin (ou à l'arrêt anticipé), avec la durée totale.
@MainActor @Observable
public final class MultiPartRunViewModel {
    public let workout: Workout
    public private(set) var partIndex = 0
    public private(set) var current: RunViewModel
    public private(set) var isFinished = false

    private let clock: any AppClock
    private let guidance: (any GuidanceOutput)?
    private let onFinished: (@MainActor (SessionRecord) -> Void)?
    private let countdown: TimeInterval
    private let profile: RunnerProfile?
    private var startedAt: Date?
    private var totalElapsed: TimeInterval = 0
    private var totalRounds = 0
    private var reported = false
    private var stopping = false
    private let location: (any LocationSource)?
    private let heartRate: (any HeartRateSource)?
    private var allHRSamples: [HRSample] = []
    private var allBlocks: [BlockResult] = []
    /// Résultat de la séance, disponible dès qu'elle est terminée (fin normale ou arrêt) et assez longue pour compter.
    public private(set) var record: SessionRecord?

    public init(
        workout: Workout,
        clock: any AppClock = SystemClock(),
        countdown: TimeInterval = 10,
        profile: RunnerProfile? = nil,
        guidance: (any GuidanceOutput)? = nil,
        location: (any LocationSource)? = nil,
        heartRate: (any HeartRateSource)? = nil,
        onFinished: (@MainActor (SessionRecord) -> Void)? = nil
    ) {
        self.location = location
        self.heartRate = heartRate
        self.profile = profile
        self.workout = workout
        self.clock = clock
        self.guidance = guidance
        self.onFinished = onFinished
        self.countdown = countdown
        // Placeholder remplacé juste après (un `self` complet est nécessaire pour capturer le callback).
        self.current = RunViewModel(workout: workout.singlePart(at: 0), clock: clock, countdown: countdown, profile: profile, guidance: guidance)
        self.current = makeViewModel(at: 0, countdown: countdown)
    }

    public var partCount: Int { workout.parts.count }
    public var isLastPart: Bool { partIndex >= partCount - 1 }

    /// « PARTIE 2 / 3 » (vide pour une séance simple).
    public var partLabel: String? {
        partCount > 1 ? "PARTIE \(partIndex + 1) / \(partCount)" : nil
    }

    public func start() {
        startedAt = clock.now()
        current.start()
    }

    /// Arrêt demandé par l'athlète : on enregistre ce qui a été fait.
    public func stopEarly() {
        guard !isFinished else { return }
        stopping = true
        current.stop()
        finish()
    }

    private func makeViewModel(at index: Int, countdown: TimeInterval) -> RunViewModel {
        RunViewModel(
            workout: workout.singlePart(at: index),
            clock: clock,
            countdown: countdown,
            profile: profile,
            guidance: guidance,
            location: location,
            heartRate: heartRate,
            onEnded: { [weak self] elapsed, rounds in self?.partEnded(elapsed: elapsed, rounds: rounds) }
        )
    }

    private func partEnded(elapsed: TimeInterval, rounds: Int) {
        guard !isFinished else { return }
        // La FC de cette partie est décalée du temps déjà écoulé : une seule courbe pour toute la séance.
        allHRSamples += current.hrSamples.map { HRSample(t: $0.t + totalElapsed, bpm: $0.bpm) }
        let offset = totalElapsed
        let index = partIndex
        allBlocks += current.blocks.map { BlockResult(title: $0.title, partIndex: index, start: $0.start + offset, end: $0.end + offset, isRest: $0.isRest, items: $0.items) }
        totalElapsed += elapsed
        // Seuls les tours des parties qui comptent des tours (pas le repos) s'additionnent.
        if !workout.parts[partIndex].isRest { totalRounds += rounds }
        if isLastPart || stopping {
            finish()
        } else {
            partIndex += 1
            // Le compte à rebours n'a lieu qu'avant la première partie : ensuite ça enchaîne.
            let next = makeViewModel(at: partIndex, countdown: 0)
            current = next
            next.start()
        }
    }

    private func finish() {
        guard !isFinished else { return }
        isFinished = true
        // Le récap s'affiche pour toute séance de plus d'une seconde ; elle n'entre dans l'historique qu'à partir de 5 s.
        guard !reported, let startedAt, totalElapsed >= 1 else { return }
        let result = SessionRecord(workout: workout, startedAt: startedAt, duration: totalElapsed, roundsCompleted: totalRounds,
                                   hrSamples: allHRSamples, blockResults: allBlocks)
        record = result
        if totalElapsed >= 5 {
            reported = true
            onFinished?(result)
        }
    }
}
