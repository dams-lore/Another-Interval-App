import Foundation
import Observation
import Domain
import TimerEngine

/// ViewModel de l'écran de séance : ne parle qu'au Domain et au TimerEngine.
@MainActor @Observable
public final class RunViewModel {
    public let workout: Workout
    public private(set) var state: RunState = .idle
    /// Exercice en cours dans le tour (AMRAP). Repart à 0 à chaque tour terminé.
    public private(set) var currentStepIndex = 0

    /// Étapes dans l'ordre où on les fait (groupes répétés dépliés) : sert aux For Time à rounds.
    private let expanded: [ExpandedStep]
    private var engine: TimerEngine
    private var detector = RunEventDetector()
    private let clock: any AppClock
    private let guidance: (any GuidanceOutput)?
    private let onFinished: (@MainActor (SessionRecord) -> Void)?
    /// Appelé une seule fois à la fin, quelle que soit la durée (sert à enchaîner les parties d'une séance).
    private let onEnded: (@MainActor (_ elapsed: TimeInterval, _ roundsCompleted: Int) -> Void)?
    private var startedAt: Date?
    private var reported = false
    private let profile: RunnerProfile?
    private let location: (any LocationSource)?
    private let heartRate: (any HeartRateSource)?
    /// Mesures de FC de cette partie (une par seconde, `t` = secondes depuis le départ du chrono).
    public private(set) var hrSamples: [HRSample] = []
    private var lastHRSampleTime: TimeInterval = -.infinity
    /// Blocs terminés de cette partie (`start` / `end` en secondes depuis le départ du chrono).
    public private(set) var blocks: [BlockResult] = []
    private var openBlock: (key: Int, title: String, isRest: Bool, items: [BlockItem], start: TimeInterval)?
    private var tracker = DistanceTracker()
    private var trackedBlock = -1
    private var lastSampleT: TimeInterval?

    public init(
        workout: Workout,
        clock: any AppClock = SystemClock(),
        countdown: TimeInterval = 10,
        profile: RunnerProfile? = nil,
        guidance: (any GuidanceOutput)? = nil,
        location: (any LocationSource)? = nil,
        heartRate: (any HeartRateSource)? = nil,
        onFinished: (@MainActor (SessionRecord) -> Void)? = nil,
        onEnded: (@MainActor (_ elapsed: TimeInterval, _ roundsCompleted: Int) -> Void)? = nil
    ) {
        self.onEnded = onEnded
        self.profile = profile
        self.location = location
        self.heartRate = heartRate
        self.workout = workout
        self.expanded = workout.format == .forTime ? workout.expandedSteps : []
        self.clock = clock
        self.guidance = guidance
        self.onFinished = onFinished
        self.engine = TimerEngine(configuration: RunConfiguration(workout: workout, countdown: countdown, profile: profile))
    }

    // MARK: - Actions

    /// Met à jour l'état affiché et déclenche les bips / vibrations (une seule fois par événement).
    public func refresh() {
        state = engine.state(at: clock.now())
        trackDistance()
        recordHeartRate()
        trackBlocks()
        for event in detector.events(for: state) {
            guidance?.play(Self.cue(for: event))
        }
        reportIfFinished()
    }

    /// Enregistre la séance une seule fois, si elle a duré plus de quelques secondes.
    private func reportIfFinished() {
        guard state.phase == .finished, !reported, let startedAt else { return }
        reported = true
        location?.stop()
        onEnded?(state.elapsed, state.roundsCompleted)
        guard state.elapsed >= 5 else { return }
        onFinished?(SessionRecord(workout: workout, startedAt: startedAt, duration: state.elapsed, roundsCompleted: state.roundsCompleted, hrSamples: hrSamples, blockResults: blocks))
    }

    static func cue(for event: RunEvent) -> GuidanceCue {
        switch event {
        case .countdownTick(let n): .countdownTick(n)
        case .go: .go
        case .tenSecondsLeft: .tenSecondsWarning
        case .blockEnded: .blockEnd
        case .sessionFinished: .sessionEnd
        }
    }

    public func start() {
        startedAt = clock.now()
        if hasDistanceBlocks { location?.start() }
        engine.start(at: clock.now())
        refresh()
    }

    public func togglePause() {
        if state.phase == .paused {
            engine.resume(at: clock.now())
        } else {
            engine.pause(at: clock.now())
        }
        refresh()
    }

    public func skip() {
        engine.skip(at: clock.now())
        refresh()
    }

    public func completeRound() {
        engine.completeRound(at: clock.now())
        refresh()
    }

    public func stop() {
        engine.finish(at: clock.now())
        refresh()
    }

    // MARK: - Fréquence cardiaque

    /// Dernière FC reçue (`nil` : pas de capteur connecté).
    public var currentBPM: Int? { heartRate?.bpm }

    /// Une mesure par seconde, seulement pendant que le chrono tourne.
    private func recordHeartRate() {
        guard state.phase == .running, let bpm = heartRate?.bpm else { return }
        let t = state.elapsed
        guard t - lastHRSampleTime >= 1 else { return }
        lastHRSampleTime = t
        hrSamples.append(HRSample(t: t, bpm: bpm))
    }

    // MARK: - Blocs effectués

    private var blockKey: Int {
        if tracksRepeatSteps { return currentExpanded?.blockKey ?? 0 }
        return isCyclic ? state.roundIndex * max(1, configuration.cycle.count) + state.blockIndex : state.roundsCompleted
    }

    private func blockInfo(for key: Int) -> (title: String, isRest: Bool, items: [BlockItem]) {
        if tracksRepeatSteps {
            let members = expanded.filter { $0.blockKey == key }
            let steps = members.map { workout.steps[$0.stepIndex] }
            let title = members.first?.round.map { "Round \($0) / \(members.first?.roundCount ?? $0)" }
                ?? steps.first.map { StepFormat.line(for: $0, includeNotes: false) } ?? "Étape"
            return (title, false, steps.filter { !$0.isRest }.map { BlockItem(step: $0) })
        }
        let all = workout.steps.filter { !$0.isRest }.map { BlockItem(step: $0) }
        if isCyclic, !workout.steps.isEmpty {
            let step = workout.steps[key % workout.steps.count]
            if configuration.format == .emom { return ("Intervalle \(key / max(1, workout.steps.count) + 1)", false, all) }
            return (StepFormat.line(for: step, includeNotes: false), step.isRest, step.isRest ? [] : [BlockItem(step: step)])
        }
        if configuration.format == .forTime, (workout.rounds ?? 1) <= 1 {
            return (workout.steps.map { StepFormat.line(for: $0, includeNotes: false) }.joined(separator: " · "), false, all)
        }
        return ("Tour \(key + 1)", false, all)
    }

    /// Ferme le bloc précédent quand on passe au suivant (ou à la fin) et ouvre le nouveau.
    private func trackBlocks() {
        guard state.phase == .running || state.phase == .finished else { return }
        let now = state.elapsed
        let key = blockKey
        if let open = openBlock, open.key != key || state.phase == .finished {
            if now - open.start >= 0.5 {
                blocks.append(BlockResult(title: open.title, start: open.start, end: now, isRest: open.isRest, items: open.items))
            }
            openBlock = nil
        }
        if openBlock == nil, state.phase == .running {
            let info = blockInfo(for: key)
            openBlock = (key, info.title, info.isRest, info.items, now)
        }
    }

    // MARK: - Distance et vitesse (blocs de course)

    private var hasDistanceBlocks: Bool { workout.steps.contains { $0.type == .distance } }

    private var currentDistanceStep: Step? {
        guard state.phase == .running || state.phase == .paused, let step = currentStep, step.type == .distance else { return nil }
        // Le GPS n'a de sens que pour une course : pas pour un rameur, un ski ou un carry.
        guard step.intensity != nil || step.isRunLike else { return nil }
        return step
    }

    /// Alimente le suivi de distance avec le dernier point GPS (repart de zéro à chaque bloc).
    private func trackDistance() {
        guard currentDistanceStep != nil else { return }
        if trackedBlock != state.blockIndex {
            trackedBlock = state.blockIndex
            tracker.reset()
            lastSampleT = nil
        }
        guard state.phase == .running, let sample = location?.latest, sample.t != lastSampleT else { return }
        lastSampleT = sample.t
        tracker.add(sample)
    }

    /// Vrai pour un bloc de distance : l'écran affiche distance, vitesse cible et vitesse réelle.
    public var showsPace: Bool { currentDistanceStep != nil }

    /// « 412 / 1000 m ».
    public var distanceProgressText: String? {
        guard let step = currentDistanceStep, let total = step.distanceMeters else { return nil }
        return "\(Int(min(tracker.distanceMeters, total).rounded())) / \(Int(total.rounded())) m"
    }

    /// « 13,5 km/h · 4:26 /km » d'après le profil (`nil` si pas d'intensité ou de record).
    public var targetPaceText: String? {
        guard let intensity = currentDistanceStep?.intensity, let profile,
              let speed = profile.targetSpeed(for: intensity) else { return nil }
        return "\(PaceFormat.speed(kmh: speed)) km/h · \(PaceFormat.pace(secondsPerKm: 3600 / speed)) /km"
    }

    /// Vitesse réelle mesurée par le GPS (`nil` : pas de signal ou accès refusé).
    public var realPaceText: String? {
        guard currentDistanceStep != nil, let speed = tracker.currentSpeedKmh, speed >= 3 else { return nil }
        return "\(PaceFormat.speed(kmh: speed)) km/h · \(PaceFormat.pace(secondsPerKm: 3600 / speed)) /km"
    }

    public var locationDenied: Bool { currentDistanceStep != nil && location?.isAuthorized == false }

    // MARK: - Valeurs affichées

    private var configuration: RunConfiguration { engine.configuration }
    private var isCyclic: Bool { configuration.isCyclic }

    /// Chrono central : compte à rebours, temps du bloc (EMOM / fractionné) ou temps écoulé.
    public var mainTimerText: String {
        switch state.phase {
        case .idle: return "00:00"
        case .countdown: return RunFormat.remaining(state.countdownRemaining)
        default:
            if let remaining = state.blockRemaining { return RunFormat.remaining(remaining) }
            // Bloc manuel (reps, distance) : on compte le temps passé sur le bloc.
            if isCyclic, let blockElapsed = state.blockElapsed { return RunFormat.elapsed(blockElapsed) }
            // AMRAP : on voit le temps qui reste (le cap), pas le temps écoulé.
            if isAmrapWithCap, let remaining = state.totalRemaining { return RunFormat.remaining(remaining) }
            return RunFormat.elapsed(state.elapsed)
        }
    }

    /// Chrono du haut : temps total écoulé.
    public var totalTimerText: String { RunFormat.elapsed(state.elapsed) }

    /// For Time à rounds : on suit les étapes une par une (départ, rounds, arrivée).
    private var tracksRepeatSteps: Bool { configuration.format == .forTime && !expanded.isEmpty && workout.hasRepeatGroups }

    private var currentExpanded: ExpandedStep? {
        guard tracksRepeatSteps else { return nil }
        return expanded[min(currentStepIndex, expanded.count - 1)]
    }

    public var roundText: String {
        if tracksRepeatSteps {
            guard let current = currentExpanded, let round = current.round, let count = current.roundCount else { return "—" }
            return "R\(round)/\(count)"
        }
        guard isCyclic else { return "R\(state.roundsCompleted + 1)" }
        return "R\(state.roundIndex + 1)/\(configuration.rounds)"
    }

    public var blockCounterText: String {
        if tracksRepeatSteps, let current = currentExpanded {
            if let round = current.round, let count = current.roundCount {
                let base = "ROUND \(round) / \(count)"
                guard workout.partnerMode == true else { return base }
                return base + " · " + PartnerTurn(round: round, roundCount: count).label
            }
            let firstGroup = workout.steps.firstIndex { ($0.repeatCount ?? 1) > 1 } ?? 0
            return current.stepIndex < firstGroup ? "DÉPART" : "ARRIVÉE"
        }
        guard isCyclic else { return "ROUND \(state.roundsCompleted + 1)" }
        if configuration.format == .emom {
            return "INTERVALLE \(state.roundIndex + 1) / \(configuration.rounds)"
        }
        return "BLOCK \(state.blockIndex + 1) / \(configuration.cycle.count)"
    }

    /// Étape en cours pour un fractionné (un bloc de la séance = une étape).
    private var currentStep: Step? {
        guard configuration.format == .intervals, !workout.steps.isEmpty else { return nil }
        return workout.steps[state.blockIndex % workout.steps.count]
    }

    public var blockTitle: String {
        if configuration.format == .emom {
            let seconds = configuration.cycle.first.flatMap { $0 } ?? 60
            let total = Int(seconds.rounded())
            return String(format: "Every %d:%02d", total / 60, total % 60)
        }
        return currentStep?.movement ?? workout.name
    }

    /// Lignes à afficher sous le titre : tout ce qu'il y a à faire pendant l'intervalle (EMOM),
    /// ou le détail du bloc courant (fractionné).
    public var blockLines: [String] {
        if configuration.format == .emom { return workout.steps.map { StepFormat.line(for: $0) } }
        if let step = currentStep, step.type != .time { return [StepFormat.line(for: step)] }
        return []
    }

    /// Vrai si le bloc courant n'a pas de durée : l'athlète le termine lui-même.
    public var currentBlockIsManual: Bool {
        isCyclic && configuration.isManualBlock(at: state.blockIndex % configuration.cycle.count)
    }

    private var isAmrapWithCap: Bool {
        configuration.format == .amrap && (configuration.capTime ?? 0) > 0
    }

    /// Vrai quand l'écran liste les exercices du tour (For Time, AMRAP) au lieu d'un titre de bloc.
    public var showsExerciseList: Bool { !isCyclic && !workout.steps.isEmpty }

    /// Un exercice par ligne (« 10 cal Bike », « 20 Jump Lunges »…).
    public var exerciseLines: [String] { workout.steps.map { StepFormat.line(for: $0, includeNotes: false) } }

    /// En AMRAP avec plusieurs exercices, on suit où l'athlète en est dans le tour.
    private var tracksSteps: Bool { configuration.format == .amrap && workout.steps.count > 1 }

    /// Exercice à surligner (`nil` si on ne suit pas les exercices un par un).
    public var highlightedStepIndex: Int? {
        if tracksRepeatSteps { return currentExpanded?.stepIndex }
        return tracksSteps ? currentStepIndex : nil
    }

    /// For Time sans tours : un seul tap pour dire « c'est fini » (pas un tap par répétition).
    private var finishesOnTap: Bool { configuration.format == .forTime && (workout.rounds ?? 1) <= 1 && !workout.hasRepeatGroups }

    public var advanceLabel: String {
        if tracksRepeatSteps, let current = currentExpanded {
            if currentStepIndex >= expanded.count - 1 { return "✓  Terminé" }
            return current.round != nil && current.isLastOfRound ? "＋  Round terminé" : "✓  Exo suivant"
        }
        if !isCyclic {
            if finishesOnTap { return "✓  Terminé" }
            guard tracksSteps else { return "＋  Tour" }
            return currentStepIndex < workout.steps.count - 1 ? "✓  Exo suivant" : "＋  Tour terminé"
        }
        return currentBlockIsManual ? "✓  Bloc terminé" : "⏭  Skip"
    }

    /// Vrai si on peut revenir d'une étape (tap en trop) : seulement quand les exercices sont suivis un par un.
    public var canUndo: Bool {
        (tracksRepeatSteps || tracksSteps) && currentStepIndex > 0 && (state.phase == .running || state.phase == .paused)
    }

    /// Annule le dernier tap « exo suivant » ; le bloc d'historique quitté est ré-ouvert, pas dupliqué.
    public func undo() {
        guard canUndo else { return }
        let before = blockKey
        currentStepIndex -= 1
        if blockKey != before, let previous = blocks.popLast() {
            openBlock = (blockKey, previous.title, previous.isRest, previous.items, previous.start)
        }
        refresh()
    }

    /// Bouton principal : bloc suivant (EMOM, fractionné) ou +1 tour (For Time, AMRAP).
    public func advance() {
        if tracksRepeatSteps {
            if currentStepIndex < expanded.count - 1 { currentStepIndex += 1 } else { stop() }
            return
        }
        if finishesOnTap {
            stop()
        } else if isCyclic {
            skip()
        } else if tracksSteps, currentStepIndex < workout.steps.count - 1 {
            currentStepIndex += 1
        } else {
            currentStepIndex = 0
            completeRound()
        }
    }

    /// Avancement du bloc courant, de 0 à 1 (`nil` si le format n'a pas de blocs).
    public var blockProgress: Double? {
        if isAmrapWithCap, let cap = configuration.capTime {
            return min(1, max(0, state.elapsed / cap))
        }
        guard let elapsed = state.blockElapsed, let remaining = state.blockRemaining else { return nil }
        let length = elapsed + remaining
        guard length > 0 else { return nil }
        return min(1, max(0, elapsed / length))
    }

    /// Blocs terminés / total (« 1 / 16 »). `nil` hors EMOM et fractionné.
    public var overallProgress: (done: Int, total: Int)? {
        guard isCyclic else { return nil }
        let perRound = configuration.cycle.count
        return (state.roundIndex * perRound + state.blockIndex, perRound * configuration.rounds)
    }

    public var isFinished: Bool { state.phase == .finished }

    /// Vrai pendant le compte à rebours d'avant départ (écran rose « Get Ready »).
    public var isCountdown: Bool { state.phase == .countdown }
}
