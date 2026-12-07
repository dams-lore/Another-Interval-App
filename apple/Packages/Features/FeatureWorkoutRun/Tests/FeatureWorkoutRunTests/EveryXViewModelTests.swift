import Foundation
import Testing
import Domain
import TestSupport
@testable import FeatureWorkoutRun

@MainActor @Suite struct EveryXViewModelTests {
    private func workout() -> Workout {
        Workout(
            name: "DARK ZONE", format: .emom,
            steps: [
                Step(type: .reps, movement: "Row", value: 20, unit: "cal"),
                Step(type: .reps, movement: "Burpees Over Row", value: 15),
                Step(type: .reps, movement: "Row", value: 20, unit: "cal"),
                Step(type: .reps, movement: "Burpees Over Row", value: 15),
            ],
            rounds: 3, intervalSeconds: 300
        )
    }

    private func makeModel(_ clock: TestClock, _ guidance: RecordingGuidanceOutput? = nil) -> EveryXViewModel {
        let model = EveryXViewModel(workout: workout(), clock: clock, guidance: guidance)
        model.countdown = 0
        return model
    }

    /// Fait avancer le temps puis valide une étape.
    private func tap(_ model: EveryXViewModel, _ clock: TestClock, after seconds: TimeInterval) {
        clock.advance(by: seconds)
        model.refresh()
        model.tap()
    }

    @Test func stopRightAwayHasNoRecapButAfterATapItDoes() {
        let clock = TestClock()
        let empty = makeModel(clock)
        empty.start()
        empty.stop()
        #expect(!empty.hasActivity) // rien fait : on ferme

        let clock2 = TestClock()
        let model = makeModel(clock2)
        model.start()
        tap(model, clock2, after: 40)
        model.stop()
        #expect(model.isFinished)
        #expect(model.hasActivity) // un récap à montrer
    }

    @Test func recapDescribesTheSession() {
        let model = makeModel(TestClock())
        #expect(model.setCount == 3)
        #expect(model.interval == 300)
        #expect(model.totalDuration == 900)
        #expect(model.stepLines.first == "20 cal Row")
        #expect(model.explanationText.contains("5:00"))
        #expect(model.explanationText.contains("15:00"))
    }

    @Test func valuesCanBeEditedBeforeStart() {
        let model = makeModel(TestClock())
        model.adjustStep(at: 0, by: -5)           // 20 -> 15 calories
        model.adjustSets(by: 2)                   // 3 -> 5 sets
        model.adjustInterval(by: 60)              // 5:00 -> 6:00
        #expect(model.stepLines[0] == "15 cal Row")
        #expect(model.setCount == 5)
        #expect(model.interval == 360)
        #expect(model.totalDuration == 1800)
    }

    @Test func theTitleCanBeChangedAndSavedBeforeStart() {
        let saved = SavedCollector()
        let model = EveryXViewModel(workout: workout(), clock: TestClock(), onSave: { saved.items.append($0) })
        model.rename("  Ma séance du mardi ")
        model.saveWorkout()
        #expect(saved.items.last?.name == "Ma séance du mardi")
        model.countdown = 0
        model.start()                       // démarrer enregistre aussi
        #expect(saved.items.count == 2)
        model.rename("Trop tard")           // plus de changement une fois lancée
        #expect(model.workout.name == "Ma séance du mardi")
    }

    @Test func anEmptyTitleIsNotSaved() {
        let saved = SavedCollector()
        let model = EveryXViewModel(workout: workout(), clock: TestClock(), onSave: { saved.items.append($0) })
        model.rename("   ")
        model.saveWorkout()
        #expect(saved.items.isEmpty)
    }

    @Test func editedValuesAreClamped() {
        let model = makeModel(TestClock())
        model.adjustStep(at: 1, by: -100)
        model.adjustSets(by: -100)
        model.adjustInterval(by: -10_000)
        model.adjustStep(at: 99, by: 1)           // étape inexistante : ignorée
        #expect(model.steps[1].value == 1)
        #expect(model.setCount == 1)
        #expect(model.interval == 60)
    }

    @Test func valuesCannotBeEditedOnceStarted() {
        let model = makeModel(TestClock())
        model.start()
        model.adjustStep(at: 0, by: 5)
        model.adjustSets(by: 1)
        #expect(model.steps[0].value == 20)
        #expect(model.setCount == 3)
    }

    @Test func notesAreNotInTheStepTitles() {
        var workout = self.workout()
        workout.steps[0].notes = "H/F : 20/16"
        let model = EveryXViewModel(workout: workout, clock: TestClock())
        #expect(model.stepLines[0] == "20 cal Row")
        #expect(model.stepNote(at: 0) == "H/F : 20/16")
        #expect(model.stepNote(at: 1) == nil)
    }

    @Test func startShowsTheFirstSet() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.start()
        clock.advance(by: 47)
        model.refresh()
        #expect(model.setNumber == 1)
        #expect(model.stepNumber == 1)
        #expect(model.windowRemainingText == "4:13")
        #expect(model.setElapsedText == "0:47")
        #expect(model.currentStepTitle == "20 cal Row")
        #expect(model.doneButtonTitle == "Row fini")
    }

    @Test func tapsRecordSplitsAndReachRest() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.start()
        tap(model, clock, after: 53)    // row 0:53
        #expect(model.stepNumber == 2)
        #expect(model.doneButtonTitle == "Burpees fini")
        tap(model, clock, after: 40)    // burpees 0:40
        tap(model, clock, after: 60)    // row 1:00
        #expect(model.doneButtonTitle == "Fin du set")   // dernière étape
        #expect(model.isResting == false)
        tap(model, clock, after: 42)    // burpees 0:42 : set fini à 3:15
        #expect(model.isResting)
        #expect(model.completionTimeText == "3:15")
        #expect(model.windowRemainingText == "1:45")
        #expect(model.nextStepTitle == "20 cal Row")
        #expect(model.segmentStates == [true, true, true, true])
    }

    @Test func nextSetStartsAutomaticallyAndKeepsTheResult() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.start()
        for seconds in [53.0, 40, 60, 42] { tap(model, clock, after: seconds) }   // set fini à 195 s
        clock.advance(by: 106)   // 301 s
        model.refresh()
        #expect(model.setNumber == 2)
        #expect(model.isResting == false)
        #expect(model.stepNumber == 1)
        let first = model.results.first
        #expect(first?.completionTime == 195)
        #expect(first?.splits.map(\.duration) == [53, 40, 60, 42])
        #expect(first?.rest == 105)
    }

    @Test func unfinishedSetIsMarkedAndNextSetStarts() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.start()
        tap(model, clock, after: 60)    // une seule étape validée
        clock.advance(by: 241)          // 301 s : le set 2 part
        model.refresh()
        #expect(model.setNumber == 2)
        #expect(model.results.first?.isCompleted == false)
        #expect(model.badges == [.notFinished, .current, .todo])
    }

    @Test func undoSetCompletionReopensTheLastStep() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.start()
        for seconds in [50.0, 40, 60, 40] { tap(model, clock, after: seconds) }
        #expect(model.isResting)
        model.undoSetCompletion()
        #expect(model.isResting == false)
        #expect(model.stepNumber == 4)
        clock.advance(by: 10)
        model.refresh()
        model.tap()
        #expect(model.isResting)
        #expect(model.completionTimeText == "3:20")   // 50+40+60+40+10 = 200 s
    }

    @Test func tapsAreIgnoredDuringRestAndBeforeStart() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.tap()
        #expect(model.results.isEmpty)
        model.start()
        for seconds in [10.0, 10, 10, 10] { tap(model, clock, after: seconds) }
        let before = model.results.count
        model.tap()
        model.tap()
        #expect(model.results.count == before)
        #expect(model.isResting)
    }

    @Test func sessionFinishesWithASummary() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.start()
        // set 1 : 195 s, set 2 : 190 s (démarre à 300 s), set 3 non fini
        for seconds in [53.0, 40, 60, 42] { tap(model, clock, after: seconds) }
        clock.advance(by: 105)   // 300 s
        model.refresh()
        for seconds in [50.0, 40, 60, 40] { tap(model, clock, after: seconds) }
        clock.advance(by: 700)   // fin des 900 s
        model.refresh()
        #expect(model.isFinished)
        let summary = model.summary
        #expect(summary.results.count == 3)
        #expect(summary.completedCount == 2)
        #expect(summary.bestTime == 190)
        #expect(summary.worstTime == 195)
        #expect(summary.spread == 5)
        #expect(model.badges == [.done, .done, .notFinished])
        #expect(model.shareText.contains("2/3 sets"))
        #expect(model.shareText.contains("Set 3 : non fini"))
    }

    @Test func stopFinishesAndKeepsWhatWasDone() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.start()
        tap(model, clock, after: 30)
        model.stop()
        #expect(model.isFinished)
        #expect(model.summary.results.count == 1)
        #expect(model.summary.results.first?.splits.count == 1)
    }

    @Test func playsStepAndSetSignals() {
        let clock = TestClock()
        let guidance = RecordingGuidanceOutput()
        let model = makeModel(clock, guidance)
        model.start()
        for seconds in [10.0, 10, 10, 10] { tap(model, clock, after: seconds) }
        let cues = guidance.cues
        #expect(cues.filter { $0 == .stepDone }.count == 3)
        #expect(cues.filter { $0 == .setDone }.count == 1)
    }

    @Test func finishedSessionIsReportedOnceWithItsSetResults() {
        let clock = TestClock()
        let reported = ReportCollector()
        let model = EveryXViewModel(workout: workout(), clock: clock, onFinished: { reported.items.append($0) })
        model.countdown = 0
        model.start()
        for seconds in [53.0, 40, 60, 42] { tap(model, clock, after: seconds) }
        clock.advance(by: 1_000)
        model.refresh()
        model.refresh()
        #expect(reported.items.count == 1)
        #expect(reported.items.first?.setResults.count == 3)
        #expect(reported.items.first?.completedSets == 1)
        #expect(reported.items.first?.workout.name == "DARK ZONE")
    }

    @Test func aSessionWithoutAnyTapIsNotRecorded() {
        let clock = TestClock()
        let reported = ReportCollector()
        let model = EveryXViewModel(workout: workout(), clock: clock, onFinished: { reported.items.append($0) })
        model.countdown = 0
        model.start()
        clock.advance(by: 20)
        model.stop()
        #expect(reported.items.isEmpty)
    }

    @Test func shareTextIncludesWorkTimeAndMovementTotals() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.start()
        tap(model, clock, after: 20)
        tap(model, clock, after: 15)
        model.stop()
        #expect(model.shareText.contains("Temps de travail"))
        #expect(model.shareText.contains("Row : "))
        #expect(model.shareText.contains("Burpees Over Row : "))
        #expect(model.shareText.contains("15 reps"))
    }

    @Test func shareTextMatchesTheSharedFormatter() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.start()
        tap(model, clock, after: 30)
        model.stop()
        #expect(model.shareText == ResultText.share(workout: model.workout, summary: model.summary))
    }

    // MARK: - Montre

    @MainActor private final class FakeWearable: WearableLink {
        var isConnected = true
        var statusText = "Connectée"
        func selectDevice() {}
        private(set) var sent: [WatchState] = []
        private var handler: (@MainActor (WatchAction) -> Void)?
        func send(_ state: WatchState) { sent.append(state) }
        func setActionHandler(_ handler: @escaping @MainActor (WatchAction) -> Void) { self.handler = handler }
        func trigger(_ action: WatchAction) { handler?(action) }
    }

    @Test func watchReceivesStateWhenTheSessionRuns() {
        let clock = TestClock()
        let watch = FakeWearable()
        let model = EveryXViewModel(workout: workout(), clock: clock, wearable: watch)
        model.countdown = 0
        model.start()
        clock.advance(by: 10)
        model.refresh()
        let state = watch.sent.last
        #expect(state?.setIndex == 1)
        #expect(state?.setCount == 3)
        #expect(state?.stepIndex == 1)
        #expect(state?.stepCount == 4)
        #expect(state?.stepTitle == "20 cal Row")
        #expect(state?.remaining == 290)
        #expect(state?.resting == false)
    }

    @Test func watchDoubleTapValidatesTheStep() {
        let clock = TestClock()
        let watch = FakeWearable()
        let model = EveryXViewModel(workout: workout(), clock: clock, wearable: watch)
        model.countdown = 0
        model.start()
        clock.advance(by: 20)
        model.refresh()
        watch.trigger(.stepDone)
        #expect(model.currentStepIndex == 1)
        #expect(watch.sent.last?.stepIndex == 2)
    }

    @Test func watchUndoAndPauseWork() {
        let clock = TestClock()
        let watch = FakeWearable()
        let model = EveryXViewModel(workout: workout(), clock: clock, wearable: watch)
        model.countdown = 0
        model.start()
        for _ in 0..<4 { clock.advance(by: 10); model.refresh(); watch.trigger(.stepDone) }
        #expect(model.isResting)
        #expect(watch.sent.last?.resting == true)
        watch.trigger(.undo)
        #expect(!model.isResting)
        watch.trigger(.pause)
        #expect(watch.sent.last?.isPaused == true)
    }

    @Test func sameStateIsNotSentTwice() {
        let clock = TestClock()
        let watch = FakeWearable()
        let model = EveryXViewModel(workout: workout(), clock: clock, wearable: watch)
        model.countdown = 0
        model.start()
        let count = watch.sent.count
        model.refresh()
        model.refresh()
        #expect(watch.sent.count == count)
    }
    // MARK: - Every X progressif, sans limite (« Dark Zone »)

    private func progressive() -> Workout {
        Workout(
            name: "DARK ZONE RETEST", format: .emom,
            steps: [
                Step(type: .reps, movement: "Row", value: 42, unit: "cal", startOffset: 0, progression: 2, alternateValue: 30),
                Step(type: .reps, movement: "Burpees", value: 20, startOffset: 180, progression: 2),
            ],
            intervalSeconds: 300
        )
    }

    private func makeProgressive(_ clock: TestClock) -> EveryXViewModel {
        let model = EveryXViewModel(workout: progressive(), clock: clock)
        model.countdown = 0
        return model
    }

    @Test func burpeesWaitForTheirWindowEvenIfRowIsDoneEarly() {
        let clock = TestClock()
        let model = makeProgressive(clock)
        model.start()
        tap(model, clock, after: 120)                 // row fini à 2:00
        #expect(model.isWaitingForStep)
        #expect(model.isResting)
        #expect(model.restTimerText == "1:00")
        model.tap()                                    // ignoré : les burpees ne sont pas ouverts
        #expect(model.currentStepIndex == 1)
        clock.advance(by: 60); model.refresh()
        #expect(!model.isWaitingForStep)
        tap(model, clock, after: 70)                   // burpees finis à 4:10
        #expect(model.results.isEmpty)
        #expect(model.isResting)
        model.refresh()
        let burpees = model.summary.results.first?.splits ?? []
        #expect(burpees.isEmpty)                       // set en cours, pas encore enregistré
    }

    @Test func burpeeSplitStartsAtTheWindowNotAtTheRowTap() {
        let clock = TestClock()
        let model = makeProgressive(clock)
        model.start()
        tap(model, clock, after: 120)
        clock.advance(by: 120); model.refresh()        // 4:00
        model.tap()                                    // burpees finis à 4:00 → 60 s de travail
        clock.advance(by: 61); model.refresh()         // set suivant
        let splits = model.results.first?.splits ?? []
        #expect(splits.count == 2)
        #expect(splits.last?.duration == 60)
    }

    @Test func undoDuringWindowWaitReopensTheRow() {
        let clock = TestClock()
        let model = makeProgressive(clock)
        model.start()
        tap(model, clock, after: 100)
        #expect(model.isWaitingForStep)
        model.undoSetCompletion()
        #expect(model.currentStepIndex == 0)
        #expect(!model.isWaitingForStep)
        #expect(!model.isResting)
    }

    @Test func eachCompletedSetAddsTheProgression() {
        let clock = TestClock()
        let model = makeProgressive(clock)
        model.start()
        #expect(model.steps.map(\.value) == [42, 20])
        tap(model, clock, after: 120)
        clock.advance(by: 100); model.refresh(); model.tap()
        clock.advance(by: 101); model.refresh()        // set 2
        #expect(model.setNumber == 2)
        #expect(model.steps.map(\.value) == [44, 22])
        #expect(model.setProgressText == "SET 2")
    }

    @Test func alternateStartLowersTheFirstValue() {
        let model = makeProgressive(TestClock())
        #expect(model.hasAlternateStart)
        #expect(model.startChoiceLabels?.standard == "42 cal")
        #expect(model.startChoiceLabels?.alternate == "30 cal")
        model.useAlternateStart = true
        #expect(model.stepLines[0] == "30 cal Row")
        #expect(model.steps.map(\.value) == [30, 20])
    }

    /// Set 1 réussi, set 2 : row fait mais burpees pas finis à la fin de l'intervalle.
    private func failSecondSet(_ clock: TestClock, _ model: EveryXViewModel) {
        model.start()
        tap(model, clock, after: 120)
        clock.advance(by: 100); model.refresh(); model.tap()          // set 1 fini à 3:40... (220 s)
        clock.advance(by: 81); model.refresh()                         // set 2 démarre (301 s)
        tap(model, clock, after: 120)                                  // row set 2
        clock.advance(by: 200); model.refresh()                        // l'intervalle se termine sans burpees
    }

    @Test func unfinishedSetAsksForTheExactScoreAndStops() {
        let clock = TestClock()
        let model = makeProgressive(clock)
        failSecondSet(clock, model)
        let failure = model.pendingFailure
        #expect(failure?.movement == "Burpees")
        #expect(failure?.target == 22)
        #expect(failure?.setIndex == 1)
        #expect(model.isPaused)
        model.resolveFailure(done: 12)
        #expect(model.isFinished)
        #expect(model.pendingFailure == nil)
        #expect(model.summary.completedCount == 1)
        #expect(model.summary.scoreText == "1 set + 12 Burpees")
    }

    @Test func failureWithZeroKeepsOnlyTheCompletedSets() {
        let clock = TestClock()
        let model = makeProgressive(clock)
        failSecondSet(clock, model)
        model.resolveFailure(done: 0)
        #expect(model.summary.scoreText == "1 set")
        #expect(model.results.count == 2)
    }

    @Test func claimingTheSetWasFinishedContinuesTheSession() {
        let clock = TestClock()
        let model = makeProgressive(clock)
        failSecondSet(clock, model)
        model.acknowledgeFinished()
        #expect(model.pendingFailure == nil)
        #expect(!model.isFinished)
        #expect(model.results.count == 2)
        #expect(model.results.allSatisfy { $0.isCompleted })
        #expect(model.setNumber == 3)
        #expect(model.steps.map(\.value) == [46, 24])
    }

    @Test func fixedEveryXNeverAsksForAScore() {
        let clock = TestClock()
        let model = makeModel(clock)
        model.start()
        clock.advance(by: 301); model.refresh()        // set 1 pas fini : le set 2 part quand même
        #expect(model.pendingFailure == nil)
        #expect(model.setNumber == 2)
    }
}

/// Reçoit les séances terminées pendant les tests.
@MainActor final class ReportCollector {
    var items: [SessionRecord] = []
}

@MainActor @Suite struct EveryXHeartRateTests {
    private func workout() -> Workout {
        Workout(name: "HR", format: .emom, steps: [Step(type: .reps, movement: "Row", value: 20)], rounds: 2, intervalSeconds: 300)
    }

    @Test func recordsOneSamplePerSecondWhileRunning() {
        let clock = TestClock()
        let sensor = FakeHeartRateSource(bpm: 120)
        let model = EveryXViewModel(workout: workout(), clock: clock, heartRate: sensor)
        model.countdown = 0
        model.start()
        for _ in 0..<10 {                    // 5 s par pas de 0,5 s
            clock.advance(by: 0.5)
            model.refresh()
        }
        #expect(model.hrSamples.count == 6)   // t = 0, 1, 2, 3, 4, 5 s
        #expect(model.hrSamples.first?.bpm == 120)
        #expect(model.currentBPM == 120)
    }

    @Test func noSensorMeansNoSamples() {
        let clock = TestClock()
        let model = EveryXViewModel(workout: workout(), clock: clock)
        model.countdown = 0
        model.start()
        clock.advance(by: 5)
        model.refresh()
        #expect(model.hrSamples.isEmpty)
        #expect(model.currentBPM == nil)
    }

    @Test func nothingIsRecordedWithoutSignalOrBeforeTheStart() {
        let clock = TestClock()
        let sensor = FakeHeartRateSource(bpm: nil)
        let model = EveryXViewModel(workout: workout(), clock: clock, heartRate: sensor)
        model.countdown = 10
        model.start()
        sensor.bpm = 130
        clock.advance(by: 5)                  // encore dans le compte à rebours
        model.refresh()
        #expect(model.hrSamples.isEmpty)
    }

    @Test func theFinishedSessionCarriesItsHeartRate() {
        let clock = TestClock()
        let sensor = FakeHeartRateSource(bpm: 150)
        let collector = ReportCollector()
        let model = EveryXViewModel(workout: workout(), clock: clock, onFinished: { collector.items.append($0) }, heartRate: sensor)
        model.countdown = 0
        model.start()
        for _ in 0..<4 {
            clock.advance(by: 2)
            model.refresh()
        }
        model.tap()                           // une étape validée : la séance mérite d'être enregistrée
        model.stop()
        let record = collector.items.first
        #expect(record != nil)
        #expect((record?.hrSamples.count ?? 0) >= 4)
    }
}

@MainActor @Suite struct EveryXErgTests {
    private func workout() -> Workout {
        Workout(
            name: "Row", format: .emom,
            steps: [
                Step(type: .reps, movement: "Row", value: 12, unit: "cal"),
                Step(type: .reps, movement: "Burpees", value: 8),
            ],
            rounds: 2, intervalSeconds: 300
        )
    }

    private func make(_ clock: TestClock, _ erg: FakeErgSource) -> EveryXViewModel {
        let model = EveryXViewModel(workout: workout(), clock: clock, erg: erg)
        model.countdown = 0
        return model
    }

    private func rows(_ erg: FakeErgSource, to calories: Int) {
        erg.reading = ErgReading(calories: calories)
    }

    @Test func aCalorieStepIsValidatedWhenTheTargetIsReached() {
        let clock = TestClock()
        let erg = FakeErgSource(calories: 100)         // le moniteur affichait déjà 100 cal
        let model = make(clock, erg)
        model.start()
        clock.advance(by: 5); model.refresh()
        #expect(model.stepNumber == 1)
        #expect(model.calorieTarget == 12)
        rows(erg, to: 108); clock.advance(by: 20); model.refresh()
        #expect(model.stepCalories == 8)
        #expect(model.stepNumber == 1)                 // pas encore 12
        rows(erg, to: 112); clock.advance(by: 15); model.refresh()
        #expect(model.stepNumber == 2)                 // 12 cal atteintes : étape validée toute seule
        #expect(model.calorieTarget == nil)            // les burpees ne sont pas en calories
    }

    @Test func theNextCalorieStepRestartsFromZero() {
        let clock = TestClock()
        let erg = FakeErgSource(calories: 0)
        let model = make(clock, erg)
        model.start()
        clock.advance(by: 1); model.refresh()
        rows(erg, to: 12); clock.advance(by: 20); model.refresh()      // étape 1 faite
        #expect(model.stepNumber == 2)
        model.tap()                                                      // burpees faits : set fini
        #expect(model.isResting)
        clock.advance(by: 300); model.refresh()                          // set 2 : on repart du compteur actuel
        #expect(model.stepNumber == 1)
        #expect(model.stepCalories == 0)
        rows(erg, to: 24); clock.advance(by: 10); model.refresh()
        #expect(model.stepNumber == 2)
    }

    @Test func aMonitorCounterResetDoesNotValidateAnything() {
        let clock = TestClock()
        let erg = FakeErgSource(calories: 500)
        let model = make(clock, erg)
        model.start()
        clock.advance(by: 1); model.refresh()
        rows(erg, to: 3); clock.advance(by: 5); model.refresh()         // compteur remis à zéro
        #expect(model.stepNumber == 1)
        rows(erg, to: 15); clock.advance(by: 5); model.refresh()
        #expect(model.stepNumber == 2)
    }

    @Test func withoutARowerNothingIsAutomatic() {
        let clock = TestClock()
        let model = EveryXViewModel(workout: workout(), clock: clock)
        model.countdown = 0
        model.start()
        clock.advance(by: 30); model.refresh()
        #expect(model.stepNumber == 1)
        #expect(model.stepCalories == nil)
    }
}

@MainActor @Suite struct EveryXErgV2Tests {
    private func workout() -> Workout {
        Workout(
            name: "Mix", format: .emom,
            steps: [
                Step(type: .reps, movement: "Row", value: 12, unit: "cal"),
                Step(type: .distance, movement: "Ski", value: 500, unit: "m"),
                Step(type: .time, movement: "Rest", value: 30, unit: "s"),
            ],
            rounds: 2, intervalSeconds: 300
        )
    }

    private func make(_ clock: TestClock, _ erg: FakeErgSource?) -> EveryXViewModel {
        let model = EveryXViewModel(workout: workout(), clock: clock, erg: erg)
        model.countdown = 0
        return model
    }

    @Test func machineIsDeducedFromTheMovementOfMeasurableSteps() {
        let clock = TestClock()
        let model = make(clock, FakeErgSource(calories: 0))
        model.start()
        clock.advance(by: 1); model.refresh()
        #expect(model.currentMachine == .row)
        model.tap()
        #expect(model.currentMachine == .ski)
    }

    @Test func aRepsStepNamedAfterAMachineIsNotAMachineStep() {
        let workout = Workout(name: "Burpees", format: .emom, steps: [Step(type: .reps, movement: "Burpees Over Row", value: 15)], rounds: 1, intervalSeconds: 300)
        let model = EveryXViewModel(workout: workout, clock: TestClock())
        #expect(model.currentMachine == nil)
    }

    @Test func aDifferentConnectedMachineIsIgnored() {
        let clock = TestClock()
        let erg = FakeErgSource(calories: 0)
        erg.reading = ErgReading(machine: .bike, calories: 0)      // le téléphone est relié au bike, l'étape est « Row »
        let model = make(clock, erg)
        model.start()
        clock.advance(by: 1); model.refresh()
        erg.reading = ErgReading(machine: .bike, calories: 50)
        clock.advance(by: 30); model.refresh()
        #expect(model.stepNumber == 1)                             // rien de validé : on reste au tap
        #expect(model.liveMetrics.isEmpty)
    }

    @Test func distanceStepsAreValidatedAutomatically() {
        let clock = TestClock()
        let erg = FakeErgSource()
        erg.reading = ErgReading(machine: .row, distanceMeters: 0, calories: 0)
        let model = make(clock, erg)
        model.start()
        clock.advance(by: 1); model.refresh()
        erg.reading = ErgReading(machine: .row, distanceMeters: 0, calories: 12)
        clock.advance(by: 20); model.refresh()                     // 12 cal : étape 1 faite
        #expect(model.stepNumber == 2)
        erg.reading = ErgReading(machine: .ski, distanceMeters: 0, calories: 12)
        clock.advance(by: 1); model.refresh()
        erg.reading = ErgReading(machine: .ski, distanceMeters: 480, calories: 20)
        clock.advance(by: 60); model.refresh()
        #expect(model.stepNumber == 2)                             // 480 m sur 500
        erg.reading = ErgReading(machine: .ski, distanceMeters: 505, calories: 21)
        clock.advance(by: 5); model.refresh()
        #expect(model.stepNumber == 3)                             // 500 m atteints
    }

    @Test func timedStepsAdvanceOnTheirOwnEvenWithoutARower() {
        let clock = TestClock()
        let model = make(clock, nil)
        model.start()
        clock.advance(by: 10); model.refresh()
        model.tap()                                                // « Row » au tap
        model.tap()                                                // « Ski » au tap
        #expect(model.stepNumber == 3)                             // le repos de 30 s démarre
        clock.advance(by: 31); model.refresh()
        #expect(model.isResting)                                   // dernière étape finie : le set est terminé
    }

    @Test func splitsCarryTheRowerMetrics() {
        let clock = TestClock()
        let erg = FakeErgSource()
        erg.reading = ErgReading(machine: .row, distanceMeters: 0, calories: 0, powerWatts: 200)
        let collector = ReportCollector()
        let model = EveryXViewModel(workout: workout(), clock: clock, onFinished: { collector.items.append($0) }, erg: erg)
        model.countdown = 0
        model.start()
        clock.advance(by: 5); model.refresh()
        erg.reading = ErgReading(machine: .row, distanceMeters: 100, calories: 12, powerWatts: 220)
        clock.advance(by: 25); model.refresh()                     // 12 cal : étape 1 validée
        model.stop()
        let split = collector.items.first?.setResults.first?.splits.first
        #expect(split?.calories == 12)
        #expect(split?.avgWatts != nil)
    }

    @Test func displayedDataFollowsTheWorkoutThenTheUsersChoice() {
        let model = make(TestClock(), nil)
        #expect(model.displayMetrics == [.calories, .distance, .pace])
        model.toggleMetric(.watts)
        model.toggleMetric(.pace)
        #expect(model.displayMetrics == [.calories, .distance, .watts])
        let burpees = EveryXViewModel(workout: Workout(name: "B", format: .emom, steps: [Step(type: .reps, movement: "Burpees", value: 10)], rounds: 1), clock: TestClock())
        #expect(burpees.displayMetrics == [.calories])
    }
}

/// Reçoit les séances enregistrées pendant les tests.
@MainActor final class SavedCollector {
    var items: [Workout] = []

}
