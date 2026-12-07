import Foundation
import Observation
import Domain
import TimerEngine

/// Données du rameur que l'utilisateur choisit d'afficher pendant la séance.
public enum ErgMetric: String, Sendable, CaseIterable, Identifiable {
    case calories, distance, pace, watts

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .calories: "Calories"
        case .distance: "Distance"
        case .pace: "Allure"
        case .watts: "Watts"
        }
    }
}

/// Une donnée du rameur affichée en direct.
public struct LiveMetric: Sendable, Equatable, Identifiable {
    public let metric: ErgMetric
    public let value: String
    public var id: String { metric.rawValue }
}

/// État visuel d'un set dans la rangée de pastilles.
public enum SetBadge: Sendable, Equatable {
    case todo, current, done, notFinished
}

/// Set non fini à temps dans un Every X « jusqu'à l'échec » : on demande à l'athlète ce qu'il a fait.
public struct FailurePrompt: Sendable, Equatable {
    public let setIndex: Int
    public let stepIndex: Int
    public let movement: String
    public let target: Double
    public let unit: String?

    /// « Combien de cal Row as-tu faites ? (objectif 44) »
    public var question: String {
        let amount = target == target.rounded() ? String(Int(target)) : String(target)
        let what = (unit == nil || unit == "reps") ? movement : "\(unit!) \(movement)"
        return "Combien de \(what) as-tu faites ? (objectif \(amount))"
    }
}

/// ViewModel du parcours « Every X × N » : un set part toutes les X minutes ; dans chaque set,
/// l'athlète enchaîne les étapes et les valide au tap. Le temps vient du `TimerEngine`
/// (intervalles), le suivi des étapes et des splits est fait ici.
@MainActor @Observable
public final class EveryXViewModel {
    /// Séance en cours : modifiable avant le départ (valeurs des étapes, nombre de sets, durée de l'intervalle).
    public private(set) var workout: Workout

    // Réglage choisi avant le départ (5 ou 10 secondes).
    public var countdown: TimeInterval = 10

    public private(set) var hasStarted = false
    public private(set) var state: RunState = .idle
    /// Sets terminés ou abandonnés (le set en cours n'y est pas encore).
    public private(set) var results: [SetResult] = []
    public private(set) var currentStepIndex = 0

    private var currentSplits: [StepSplit] = []
    private var stepStart: TimeInterval = 0
    private var completionTime: TimeInterval?
    private var trackedSet = 0
    private var finalized = false
    private var stepStarts: [TimeInterval] = []
    private var currentSetRecorded = false
    private var failureStopped = false
    /// Every X sans limite : set non fini, chrono en pause en attendant la réponse de l'athlète.
    public private(set) var pendingFailure: FailurePrompt?
    /// Départ alternatif choisi avant le départ (ex. 30 cal au lieu de 42).
    public var useAlternateStart = false

    private var engine: TimerEngine?
    private var detector = RunEventDetector()
    private let clock: any AppClock
    private let guidance: (any GuidanceOutput)?
    private let onFinished: (@MainActor (SessionRecord) -> Void)?
    private let onSave: (@MainActor (Workout) -> Void)?
    private var startedAt: Date?

    /// Capteur de fréquence cardiaque (facultatif) et mesures enregistrées pendant la séance.
    public let heartRate: (any HeartRateSource)?
    /// Rameur Concept2 (facultatif) : valide automatiquement les étapes en calories.
    public let erg: (any ErgSource)?
    private var tracker = ErgStepTracker()
    /// Montre reliée (facultative) : reçoit l'état de la séance, renvoie les actions (double tap).
    public let wearable: (any WearableLink)?
    private var lastSentWatchState: WatchState?
    /// Données à afficher pendant la séance : choisies par l'utilisateur sur l'écran de départ (par défaut selon les étapes).
    public var displayMetrics: Set<ErgMetric> = []
    public private(set) var hrSamples: [HRSample] = []
    private var lastHRSampleTime: TimeInterval = -.infinity

    /// `onFinished` est appelé une seule fois, à la fin de la séance, avec le résultat à enregistrer ;
    /// `onSave` enregistre la séance (titre et valeurs modifiés avant le départ).
    public init(
        workout: Workout,
        clock: any AppClock = SystemClock(),
        guidance: (any GuidanceOutput)? = nil,
        onFinished: (@MainActor (SessionRecord) -> Void)? = nil,
        onSave: (@MainActor (Workout) -> Void)? = nil,
        heartRate: (any HeartRateSource)? = nil,
        erg: (any ErgSource)? = nil,
        wearable: (any WearableLink)? = nil
    ) {
        self.workout = workout
        self.clock = clock
        self.guidance = guidance
        self.onFinished = onFinished
        self.onSave = onSave
        self.heartRate = heartRate
        self.erg = erg
        self.wearable = wearable
        displayMetrics = Self.defaultMetrics(for: workout)
    }

    /// Calories si une étape est en calories ; distance et allure si une étape est en distance ; sinon calories.
    static func defaultMetrics(for workout: Workout) -> Set<ErgMetric> {
        var metrics: Set<ErgMetric> = []
        if workout.steps.contains(where: { $0.unit == "cal" }) { metrics.insert(.calories) }
        if workout.steps.contains(where: { $0.type == .distance }) { metrics.formUnion([.distance, .pace]) }
        return metrics.isEmpty ? [.calories] : metrics
    }

    // MARK: - Données de la séance

    /// Étapes du set en cours : valeurs de départ (ou alternatives) + progression × sets terminés.
    public var steps: [Step] {
        workout.steps.map { $0.resolved(forSet: trackedSet, useAlternate: useAlternateStart) }
    }
    public var isOpenEnded: Bool { workout.isOpenEnded }
    /// Vrai si une étape propose un autre départ (ex. 42 / 30 cal).
    public var hasAlternateStart: Bool { workout.steps.contains { $0.alternateValue != nil } }
    /// Libellés des deux départs : « 42 cal » / « 30 cal ».
    public var startChoiceLabels: (standard: String, alternate: String)? {
        guard let step = workout.steps.first(where: { $0.alternateValue != nil }), let alternate = step.alternateValue else { return nil }
        func label(_ v: Double) -> String {
            let n = v == v.rounded() ? String(Int(v)) : String(v)
            return (step.unit == nil || step.unit == "reps") ? n : "\(n) \(step.unit!)"
        }
        return (label(step.value), label(alternate))
    }
    /// « SET 3 / 6 » ou « SET 3 » quand il n'y a pas de limite.
    public var setProgressText: String { isOpenEnded ? "SET \(setNumber)" : "SET \(setNumber) / \(setCount)" }
    public var setCount: Int { workout.setCount }
    public var interval: TimeInterval { workout.effectiveInterval }
    public var totalDuration: TimeInterval { interval * Double(setCount) }
    public var stepLines: [String] { steps.map { StepFormat.line(for: $0, includeNotes: false) } }

    /// Remarque d'une étape (ex. « H/F : 20/16 »), affichée en petit sur le récap.
    public func stepNote(at index: Int) -> String? {
        guard steps.indices.contains(index), let note = steps[index].notes, !note.isEmpty else { return nil }
        return note
    }

    // MARK: - Modification avant le départ

    /// Change le titre de la séance (avant le départ).
    public func rename(_ name: String) {
        guard !hasStarted else { return }
        workout.name = name
    }

    /// Enregistre la séance telle qu'elle est (titre, valeurs, intervalle). Un titre vide est refusé.
    public func saveWorkout() {
        let trimmed = workout.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        workout.name = trimmed
        onSave?(workout)
    }

    public func adjustStep(at index: Int, by delta: Double) {
        guard !hasStarted, workout.steps.indices.contains(index) else { return }
        if useAlternateStart, let alternate = workout.steps[index].alternateValue {
            workout.steps[index].alternateValue = max(1, alternate + delta)
        } else {
            workout.steps[index].value = max(1, workout.steps[index].value + delta)
        }
    }

    public func adjustSets(by delta: Int) {
        guard !hasStarted else { return }
        workout.rounds = min(20, max(1, setCount + delta))
    }

    public func adjustInterval(by delta: TimeInterval) {
        guard !hasStarted else { return }
        workout.intervalSeconds = min(1800, max(60, interval + delta))
    }

    // MARK: - Actions

    public func start() {
        guard !hasStarted else { return }
        saveWorkout()   // les modifications faites avant le départ sont conservées
        stepStart = steps.first?.startOffset ?? 0
        var newEngine = TimerEngine(configuration: RunConfiguration(workout: workout, countdown: countdown))
        startedAt = clock.now()
        newEngine.start(at: clock.now())
        engine = newEngine
        hasStarted = true
        wearable?.setActionHandler { [weak self] action in self?.handle(action) }
        refresh()
    }

    /// Action venue de la montre : mêmes effets que sur l'iPhone.
    func handle(_ action: WatchAction) {
        switch action {
        case .stepDone: tap()
        case .undo: undoSetCompletion()
        case .pause: togglePause()
        }
        refresh()
    }

    /// État à envoyer à la montre ; `nil` tant que la séance n'est pas en cours (compte à rebours, fin).
    var watchState: WatchState? {
        guard hasStarted, state.phase == .running || state.phase == .paused else { return nil }
        let resting = isResting
        return WatchState(
            setIndex: min(state.roundIndex + 1, setCount), setCount: setCount,
            stepIndex: resting ? 0 : stepNumber, stepCount: steps.count,
            stepTitle: resting ? "" : currentStepTitle,
            remaining: Int((state.blockRemaining ?? 0).rounded(.up)), duration: Int(interval),
            resting: resting, isPaused: state.phase == .paused,
            metrics: resting ? [] : watchMetrics
        )
    }

    /// Données du rameur au format court de la montre (« CAL 12 », « PACE 1:52 »…).
    var watchMetrics: [WatchMetric] {
        guard let reading = liveReading else { return [] }
        var items: [WatchMetric] = []
        for metric in ErgMetric.allCases where displayMetrics.contains(metric) {
            switch metric {
            case .calories:
                if let done = tracker.calories(for: reading) { items.append(WatchMetric(label: "CAL", value: "\(done)")) }
            case .distance:
                if let done = tracker.distance(for: reading) { items.append(WatchMetric(label: "DIST", value: "\(Int(done)) m")) }
            case .pace:
                if let pace = reading.paceSecondsPer500m { items.append(WatchMetric(label: "PACE", value: TimeFormat.short(pace))) }
            case .watts:
                if let watts = reading.powerWatts { items.append(WatchMetric(label: "WATTS", value: "\(watts)")) }
            }
        }
        return items
    }

    private func sendToWatch() {
        guard let wearable, let current = watchState, current != lastSentWatchState else { return }
        lastSentWatchState = current
        wearable.send(current)
    }

    /// Met à jour l'affichage et déclenche les signaux (appelé ~5 fois par seconde).
    public func refresh() {
        guard let engine else { return }
        state = engine.state(at: clock.now())
        recordHeartRate()
        syncSet()
        validateAutomatically()
        sendToWatch()
        for event in detector.events(for: state) {
            guidance?.play(RunViewModel.cue(for: event))
        }
    }

    /// Valide l'étape en cours ; la dernière étape termine le set.
    public func tap() {
        guard hasStarted, state.phase == .running, completionTime == nil, pendingFailure == nil, !isWaitingForStep,
              let setElapsed = state.blockElapsed, currentStepIndex < steps.count else { return }
        let step = steps[currentStepIndex]
        let metrics = ergApplies ? tracker.metrics(for: erg?.reading, at: setElapsed) : nil
        currentSplits.append(StepSplit(stepIndex: currentStepIndex, movement: step.movement, duration: setElapsed - stepStart, metrics: metrics))
        stepStarts.append(stepStart)
        stepStart = setElapsed
        currentStepIndex += 1
        // Fenêtre : l'étape suivante ne démarre qu'à son heure, même si on a fini plus tôt (le temps gagné est du repos).
        if currentStepIndex < steps.count, let offset = steps[currentStepIndex].startOffset, offset > setElapsed {
            stepStart = offset
        }
        tracker.begin(with: liveReading, at: setElapsed)        // l'étape suivante repart de zéro
        if currentStepIndex >= steps.count {
            completionTime = setElapsed
            guidance?.play(.setDone)
        } else {
            guidance?.play(.stepDone)
        }
    }

    /// « Annuler, set pas fini » : corrige un tap fait trop tôt et reprend la dernière étape.
    public func undoSetCompletion() {
        guard completionTime != nil || isWaitingForStep, state.phase != .finished, pendingFailure == nil else { return }
        completionTime = nil
        if let last = currentSplits.popLast() {
            currentStepIndex = last.stepIndex
            stepStart = stepStarts.popLast() ?? (stepStart - last.duration)
        }
        tracker.begin(with: liveReading, at: state.blockElapsed ?? stepStart)
    }

    public func togglePause() {
        guard var engine else { return }
        if state.phase == .paused {
            engine.resume(at: clock.now())
        } else {
            engine.pause(at: clock.now())
        }
        self.engine = engine
        refresh()
    }

    public func stop() {
        guard var engine else { return }
        engine.finish(at: clock.now())
        self.engine = engine
        refresh()
    }

    // MARK: - Suivi des sets

    private func syncSet() {
        guard state.phase != .idle, state.phase != .countdown else { return }
        if failureStopped {
            if state.phase == .finished, !finalized {
                finalized = true
                reportResult()
            }
            return
        }
        if pendingFailure != nil { return }
        if state.roundIndex != trackedSet {
            // Every X sans limite : le set n'est pas fini à temps → on s'arrête et on demande le score exact.
            if workout.isOpenEnded, completionTime == nil, state.phase == .running {
                beginFailure()
                return
            }
            // Un nouveau set démarre (automatiquement, même si le précédent n'est pas fini).
            finalizeCurrentSet()
            // Sets entièrement écoulés pendant que l'app était en arrière-plan : non finis.
            for skipped in (trackedSet + 1)..<max(trackedSet + 1, state.roundIndex) {
                results.append(SetResult(setIndex: skipped, completionTime: nil, interval: interval))
            }
            trackedSet = state.roundIndex
            currentSplits = []
            currentStepIndex = 0
            stepStarts = []
            stepStart = steps.first?.startOffset ?? 0
            currentSetRecorded = false
            completionTime = nil
            tracker.begin(with: liveReading, at: 0)
        }
        if state.phase == .finished, !finalized {
            finalizeCurrentSet()
            finalized = true
            reportResult()
        }
    }

    /// Une mesure de FC par seconde, seulement pendant que le chrono tourne.
    private func recordHeartRate() {
        guard state.phase == .running, let bpm = heartRate?.bpm else { return }
        let t = state.elapsed
        guard t - lastHRSampleTime >= 1 else { return }
        lastHRSampleTime = t
        hrSamples.append(HRSample(t: t, bpm: bpm))
    }

    /// Machine de l'étape en cours, déduite de son nom (« Row », « Ski », « Bike ») : seulement pour les étapes mesurables
    /// (en calories, en distance ou en temps). « Burpees Over Row » (des reps) n'est pas une étape de machine.
    public var currentMachine: ErgMachine? {
        guard currentStepIndex < steps.count else { return nil }
        let step = steps[currentStepIndex]
        guard step.unit == "cal" || step.type == .distance || step.type == .time else { return nil }
        return ErgMachine.machine(forMovement: step.movement)
    }

    /// Vrai si le téléphone est relié à la machine de l'étape en cours (sinon : validation au tap, rien n'est mesuré).
    private var ergApplies: Bool {
        guard let reading = erg?.reading, let machine = currentMachine else { return false }
        return reading.machine == nil || reading.machine == machine
    }

    /// Données du rameur valables pour l'étape en cours.
    var liveReading: ErgReading? { ergApplies ? erg?.reading : nil }

    /// Objectif en calories de l'étape en cours (« 12 cal Row »), `nil` si l'étape n'est pas en calories.
    public var calorieTarget: Int? {
        guard !steps.isEmpty, currentStepIndex < steps.count, completionTime == nil else { return nil }
        let step = steps[currentStepIndex]
        return step.unit == "cal" ? Int(step.value) : nil
    }

    /// Objectif en mètres de l'étape en cours, `nil` si l'étape n'est pas en distance.
    public var distanceTarget: Double? {
        guard currentStepIndex < steps.count, completionTime == nil else { return nil }
        let step = steps[currentStepIndex]
        guard step.type == .distance else { return nil }
        switch step.unit {
        case "km": return step.value * 1000
        case "mi": return step.value * 1609.344
        default: return step.value
        }
    }

    /// Calories brûlées depuis le début de l'étape en cours, d'après le rameur (`nil` : pas relié à la machine).
    public var stepCalories: Int? { tracker.calories(for: liveReading) }

    /// Données du rameur à afficher en direct, selon le choix de l'utilisateur (vide si le téléphone n'est pas relié).
    public var liveMetrics: [LiveMetric] {
        guard let reading = liveReading else { return [] }
        var items: [LiveMetric] = []
        for metric in ErgMetric.allCases where displayMetrics.contains(metric) {
            switch metric {
            case .calories:
                guard let done = tracker.calories(for: reading) else { continue }
                items.append(LiveMetric(metric: metric, value: calorieTarget.map { "\(min(done, $0)) / \($0) cal" } ?? "\(done) cal"))
            case .distance:
                guard let done = tracker.distance(for: reading) else { continue }
                items.append(LiveMetric(metric: metric, value: distanceTarget.map { "\(Int(done)) / \(Int($0)) m" } ?? "\(Int(done)) m"))
            case .pace:
                guard let pace = reading.paceSecondsPer500m else { continue }
                items.append(LiveMetric(metric: metric, value: "\(TimeFormat.short(pace)) /500m"))
            case .watts:
                guard let watts = reading.powerWatts else { continue }
                items.append(LiveMetric(metric: metric, value: "\(watts) W"))
            }
        }
        return items
    }

    public func toggleMetric(_ metric: ErgMetric) {
        if displayMetrics.contains(metric) { displayMetrics.remove(metric) } else { displayMetrics.insert(metric) }
    }

    /// Validation automatique : temps écoulé (étape chronométrée), ou objectif atteint sur le rameur (calories, distance)
    /// quand le téléphone est relié à la bonne machine. Sinon : au tap, comme d'habitude.
    private func validateAutomatically() {
        guard state.phase == .running, completionTime == nil, currentStepIndex < steps.count,
              let setElapsed = state.blockElapsed else { return }
        let step = steps[currentStepIndex]
        if step.type == .time, step.value > 0, setElapsed - stepStart >= step.value {
            tap()
            return
        }
        guard ergApplies, let reading = erg?.reading else { return }
        tracker.observe(reading)
        if let target = calorieTarget, let done = tracker.calories(for: reading), done >= target {
            tap()
        } else if let target = distanceTarget, let done = tracker.distance(for: reading), done >= target {
            tap()
        }
    }

    /// FC affichée pendant la séance (« ♥ 142 »).
    public var currentBPM: Int? { heartRate?.bpm }

    /// Enregistre la séance seulement si l'athlète a vraiment fait quelque chose.
    /// Vrai si au moins un set a été commencé ou fini : il y a alors un récap à montrer après Stop.
    public var hasActivity: Bool { results.contains { $0.isCompleted || !$0.splits.isEmpty } || currentSplits.count > 0 }

    private func reportResult() {
        let didSomething = results.contains { $0.isCompleted || !$0.splits.isEmpty }
        guard didSomething, let startedAt else { return }
        let record = SessionRecord(
            workout: workout, startedAt: startedAt, duration: state.elapsed,
            roundsCompleted: results.filter(\.isCompleted).count, setResults: summary.results,
            hrSamples: hrSamples
        )
        onFinished?(record)
    }

    private func finalizeCurrentSet(partial: PartialScore? = nil) {
        guard !currentSetRecorded else { return }
        currentSetRecorded = true
        results.append(SetResult(setIndex: trackedSet, splits: currentSplits, completionTime: completionTime, interval: interval, partial: partial))
    }

    // MARK: - Échec (Every X sans limite)

    private func beginFailure() {
        guard let current = steps[safe: currentStepIndex] else { return }
        pendingFailure = FailurePrompt(setIndex: trackedSet, stepIndex: currentStepIndex, movement: current.movement, target: current.value, unit: current.unit)
        if var engine {
            engine.pause(at: clock.now())
            self.engine = engine
        }
        state = engine?.state(at: clock.now()) ?? state
        guidance?.play(.setDone)
    }

    /// L'athlète indique ce qu'il a fait de l'étape ratée : le set est noté non fini, la séance s'arrête.
    public func resolveFailure(done: Double) {
        guard let failure = pendingFailure, var engine else { return }
        let partial = done > 0 ? PartialScore(movement: failure.movement, done: min(done, failure.target), target: failure.target, unit: failure.unit) : nil
        finalizeCurrentSet(partial: partial)
        pendingFailure = nil
        failureStopped = true
        engine.finish(at: clock.now())
        self.engine = engine
        refresh()
    }

    /// « J'avais fini, on continue » : le set est compté réussi à la limite de l'intervalle et la séance repart.
    public func acknowledgeFinished() {
        guard pendingFailure != nil, var engine else { return }
        for index in currentStepIndex..<steps.count {
            currentSplits.append(StepSplit(stepIndex: index, movement: steps[index].movement, duration: 0))
        }
        completionTime = interval
        finalizeCurrentSet()
        pendingFailure = nil
        engine.resume(at: clock.now())
        self.engine = engine
        refresh()
    }

    /// Étape en attente de sa fenêtre (« Burpees à 3:00 ») : l'athlète est au repos.
    public var isWaitingForStep: Bool {
        guard hasStarted, state.phase == .running || state.phase == .paused, completionTime == nil,
              currentStepIndex < steps.count, let elapsed = state.blockElapsed else { return false }
        return (steps[currentStepIndex].startOffset ?? 0) > elapsed
    }

    /// Temps restant avant le début de la prochaine étape.
    public var waitRemainingText: String {
        guard currentStepIndex < steps.count else { return "0:00" }
        return RunFormat.short(max(0, (steps[currentStepIndex].startOffset ?? 0) - (state.blockElapsed ?? 0)), roundingUp: true)
    }

    /// Gros chrono de l'écran de repos : attente de la fenêtre, sinon temps avant le prochain set.
    public var restTimerText: String { isWaitingForStep ? waitRemainingText : windowRemainingText }

    public var undoButtonTitle: String {
        if isWaitingForStep, let last = currentSplits.last {
            return "Annuler \(last.movement.split(separator: " ").first.map(String.init) ?? last.movement)"
        }
        return "Annuler, set pas fini"
    }

    // MARK: - Valeurs affichées

    public var isFinished: Bool { state.phase == .finished }
    public var isCountdown: Bool { state.phase == .countdown }
    public var isPaused: Bool { state.phase == .paused }

    /// Set terminé, on attend le prochain : écran de repos.
    public var isResting: Bool { (completionTime != nil || isWaitingForStep) && !isFinished }

    public var setNumber: Int { min(state.roundIndex + 1, setCount) }
    public var stepNumber: Int { min(currentStepIndex + 1, max(1, steps.count)) }

    public var currentStepTitle: String {
        guard !steps.isEmpty else { return workout.name }
        return StepFormat.line(for: steps[min(currentStepIndex, steps.count - 1)], includeNotes: false)
    }

    /// Titre du bouton principal : « Row fini » (nom de l'étape + fini), « Fin du set » sur la dernière étape.
    public var doneButtonTitle: String {
        guard !steps.isEmpty else { return "Fin du set" }
        if currentStepIndex >= steps.count - 1 { return "Fin du set" }
        let name = steps[currentStepIndex].movement
        let shortName = name.split(separator: " ").first.map(String.init) ?? name
        return "\(shortName) fini"
    }

    /// Première étape du prochain set (écran de repos).
    public var nextStepTitle: String? {
        if isWaitingForStep, let current = steps[safe: currentStepIndex] { return StepFormat.line(for: current, includeNotes: false) }
        guard state.roundIndex + 1 < setCount, let first = workout.steps.first?.resolved(forSet: state.roundIndex + 1, useAlternate: useAlternateStart) else { return nil }
        return StepFormat.line(for: first, includeNotes: false)
    }

    public var countdownText: String { String(Int(state.countdownRemaining.rounded(.up))) }
    /// Gros chrono : temps restant avant le prochain set.
    public var windowRemainingText: String { RunFormat.short(state.blockRemaining ?? 0, roundingUp: true) }
    public var setElapsedText: String { RunFormat.short(state.blockElapsed ?? 0) }
    public var totalElapsedText: String { RunFormat.short(state.elapsed) }
    public var completionTimeText: String { RunFormat.short(completionTime ?? 0) }

    /// Segments d'avancement des étapes du set en cours (vrai = étape validée).
    public var segmentStates: [Bool] {
        (0..<max(1, steps.count)).map { $0 < currentStepIndex }
    }

    /// Nombre de pastilles : tous les sets, ou (sans limite) les sets faits + quelques à venir.
    public var visibleSetCount: Int { isOpenEnded ? min(setCount, max(8, state.roundIndex + 2)) : setCount }

    public var badges: [SetBadge] {
        (0..<visibleSetCount).map { index in
            if let result = results.first(where: { $0.setIndex == index }) {
                return result.isCompleted ? .done : .notFinished
            }
            if index == state.roundIndex, hasStarted, !isFinished { return completionTime != nil ? .done : .current }
            return .todo
        }
    }

    // MARK: - Récap de fin

    public var summary: EveryXSummary { EveryXSummary(results: results.sorted { $0.setIndex < $1.setIndex }, totalSets: isOpenEnded ? max(results.count, 1) : setCount) }

    /// Texte à copier : « Copier le résultat ».
    public var shareText: String { ResultText.share(workout: workout, summary: summary) }

    /// Phrase d'explication du récap de départ.
    public var explanationText: String { workout.everyXExplanation }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
