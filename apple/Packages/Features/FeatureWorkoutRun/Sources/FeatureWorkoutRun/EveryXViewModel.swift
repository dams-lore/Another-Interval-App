import Foundation
import Observation
import Domain
import TimerEngine

/// État visuel d'un set dans la rangée de pastilles.
public enum SetBadge: Sendable, Equatable {
    case todo, current, done, notFinished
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
    private var ergBaseline: Int?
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
        erg: (any ErgSource)? = nil
    ) {
        self.workout = workout
        self.clock = clock
        self.guidance = guidance
        self.onFinished = onFinished
        self.onSave = onSave
        self.heartRate = heartRate
        self.erg = erg
    }

    // MARK: - Données de la séance

    public var steps: [Step] { workout.steps }
    public var setCount: Int { workout.setCount }
    public var interval: TimeInterval { workout.effectiveInterval }
    public var totalDuration: TimeInterval { interval * Double(setCount) }
    public var stepLines: [String] { workout.recapLines }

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
        workout.steps[index].value = max(1, workout.steps[index].value + delta)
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
        var newEngine = TimerEngine(configuration: RunConfiguration(workout: workout, countdown: countdown))
        startedAt = clock.now()
        newEngine.start(at: clock.now())
        engine = newEngine
        hasStarted = true
        refresh()
    }

    /// Met à jour l'affichage et déclenche les signaux (appelé ~5 fois par seconde).
    public func refresh() {
        guard let engine else { return }
        state = engine.state(at: clock.now())
        recordHeartRate()
        syncSet()
        validateCalorieStep()
        for event in detector.events(for: state) {
            guidance?.play(RunViewModel.cue(for: event))
        }
    }

    /// Valide l'étape en cours ; la dernière étape termine le set.
    public func tap() {
        guard hasStarted, state.phase == .running, completionTime == nil,
              let setElapsed = state.blockElapsed, currentStepIndex < steps.count else { return }
        let step = steps[currentStepIndex]
        currentSplits.append(StepSplit(stepIndex: currentStepIndex, movement: step.movement, duration: setElapsed - stepStart))
        stepStart = setElapsed
        currentStepIndex += 1
        ergBaseline = erg?.reading?.calories      // l'étape suivante repart de zéro calorie
        if currentStepIndex >= steps.count {
            completionTime = setElapsed
            guidance?.play(.setDone)
        } else {
            guidance?.play(.stepDone)
        }
    }

    /// « Annuler, set pas fini » : corrige un tap fait trop tôt et reprend la dernière étape.
    public func undoSetCompletion() {
        guard completionTime != nil, state.phase != .finished else { return }
        completionTime = nil
        ergBaseline = erg?.reading?.calories
        if let last = currentSplits.popLast() {
            currentStepIndex = last.stepIndex
            stepStart -= last.duration
        }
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
        if state.roundIndex != trackedSet {
            // Un nouveau set démarre (automatiquement, même si le précédent n'est pas fini).
            finalizeCurrentSet()
            // Sets entièrement écoulés pendant que l'app était en arrière-plan : non finis.
            for skipped in (trackedSet + 1)..<max(trackedSet + 1, state.roundIndex) {
                results.append(SetResult(setIndex: skipped, completionTime: nil, interval: interval))
            }
            trackedSet = state.roundIndex
            currentSplits = []
            currentStepIndex = 0
            stepStart = 0
            completionTime = nil
            ergBaseline = erg?.reading?.calories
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

    /// Objectif en calories de l'étape en cours (« 12 cal Row »), `nil` si l'étape n'est pas en calories.
    public var calorieTarget: Int? {
        guard !steps.isEmpty, currentStepIndex < steps.count, completionTime == nil else { return nil }
        let step = steps[currentStepIndex]
        return step.unit == "cal" ? Int(step.value) : nil
    }

    /// Calories brûlées depuis le début de l'étape en cours, d'après le rameur (`nil` : pas de rameur connecté).
    public var stepCalories: Int? {
        guard let total = erg?.reading?.calories, let base = ergBaseline else { return nil }
        return max(0, total - base)
    }

    /// Étape en calories : on la valide toute seule dès que l'objectif est atteint sur le rameur.
    private func validateCalorieStep() {
        guard let erg, state.phase == .running, completionTime == nil, let total = erg.reading?.calories else { return }
        guard let base = ergBaseline, total >= base else {
            ergBaseline = total        // premier relevé, ou compteur du moniteur remis à zéro
            return
        }
        guard let target = calorieTarget, total - base >= target else { return }
        tap()
    }

    /// FC affichée pendant la séance (« ♥ 142 »).
    public var currentBPM: Int? { heartRate?.bpm }

    /// Enregistre la séance seulement si l'athlète a vraiment fait quelque chose.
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

    private func finalizeCurrentSet() {
        results.append(SetResult(setIndex: trackedSet, splits: currentSplits, completionTime: completionTime, interval: interval))
    }

    // MARK: - Valeurs affichées

    public var isFinished: Bool { state.phase == .finished }
    public var isCountdown: Bool { state.phase == .countdown }
    public var isPaused: Bool { state.phase == .paused }

    /// Set terminé, on attend le prochain : écran de repos.
    public var isResting: Bool { completionTime != nil && !isFinished }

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
        guard state.roundIndex + 1 < setCount, let first = steps.first else { return nil }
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

    public var badges: [SetBadge] {
        (0..<setCount).map { index in
            if let result = results.first(where: { $0.setIndex == index }) {
                return result.isCompleted ? .done : .notFinished
            }
            if index == state.roundIndex, hasStarted, !isFinished { return completionTime != nil ? .done : .current }
            return .todo
        }
    }

    // MARK: - Récap de fin

    public var summary: EveryXSummary { EveryXSummary(results: results.sorted { $0.setIndex < $1.setIndex }, totalSets: setCount) }

    /// Texte à copier : « Copier le résultat ».
    public var shareText: String { ResultText.share(workout: workout, summary: summary) }

    /// Phrase d'explication du récap de départ.
    public var explanationText: String { workout.everyXExplanation }
}
