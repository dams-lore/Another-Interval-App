import Foundation
import Testing
import Domain

@Suite struct DomainTests {
    @Test func workoutFormatsAreStable() {
        #expect(WorkoutFormat.allCases.map(\.rawValue) == ["forTime", "amrap", "emom", "intervals"])
    }

    @Test func workoutFormatRoundTripsThroughJSON() throws {
        let data = try JSONEncoder().encode(WorkoutFormat.emom)
        #expect(try JSONDecoder().decode(WorkoutFormat.self, from: data) == .emom)
    }

    @Test func systemClockReturnsCurrentTime() {
        let before = Date()
        let now = SystemClock().now()
        #expect(now >= before)
    }
}

@Suite struct WorkoutTests {
    private func step(_ type: StepType = .time, value: Double = 30) -> Step {
        Step(type: type, movement: "Burpees", value: value)
    }

    @Test func validWorkoutPasses() throws {
        let workout = Workout(name: "Fran", format: .forTime, steps: [step(.reps, value: 21)])
        try workout.validate()
    }

    @Test func emptyNameIsRejected() {
        let workout = Workout(name: "  ", format: .forTime, steps: [step()])
        #expect(throws: DomainError.self) { try workout.validate() }
    }

    @Test func workoutWithoutStepsIsRejected() {
        let workout = Workout(name: "Vide", format: .forTime)
        #expect(throws: DomainError.self) { try workout.validate() }
    }

    @Test func amrapRequiresPositiveCap() {
        let bad = Workout(name: "Cindy", format: .amrap, steps: [step()], capTime: 0)
        #expect(throws: DomainError.self) { try bad.validate() }
        let good = Workout(name: "Cindy", format: .amrap, steps: [step()], capTime: 1200)
        #expect((try? good.validate()) != nil)
    }

    @Test func emomRejectsNonPositiveRoundsButAcceptsOpenEnded() {
        let bad = Workout(name: "E", format: .emom, steps: [step()], rounds: 0)
        #expect(throws: DomainError.self) { try bad.validate() }
        let open = Workout(name: "E", format: .emom, steps: [step()], intervalSeconds: 300)   // « as long as possible »
        #expect((try? open.validate()) != nil)
        #expect(open.isOpenEnded)
        #expect(open.setCount == Workout.openEndedSetCap)
        #expect(open.recapHeader == "EVERY 5:00 · JUSQU'À L'ÉCHEC")
        #expect(open.everyXExplanation.contains("premier set non fini"))
        let good = Workout(name: "E", format: .emom, steps: [step()], rounds: 10)
        #expect((try? good.validate()) != nil)
    }

    @Test func selectingAVariantAppliesItsValues() {
        let rx = WorkoutVariant(label: "RX", format: .intervals, steps: [step(.reps, value: 10)], rounds: 4)
        let inter = WorkoutVariant(label: "Inter", format: .amrap, steps: [step(.reps, value: 5)], capTime: 600)
        let workout = Workout(name: "C2B", format: rx.format, steps: rx.steps, rounds: 4, variants: [rx, inter], variantIndex: 0)
        #expect(workout.hasVariants)
        let picked = workout.selectingVariant(at: 1)
        #expect(picked.format == .amrap)
        #expect(picked.steps[0].value == 5)
        #expect(picked.capTime == 600)
        #expect(picked.variantIndex == 1)
        #expect(picked.variants.count == 2)
        #expect(picked.selectingVariant(at: 0).rounds == 4)       // retour au premier niveau sans perte
        #expect(workout.selectingVariant(at: 9) == workout)       // index inconnu : inchangé
        #expect(Workout(name: "x", format: .forTime, steps: [step()]).hasVariants == false)
    }

    @Test func workoutWithoutVariantsKeysStillDecodes() throws {
        let workout = Workout(name: "x", format: .forTime, steps: [step()])
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(workout)) as! [String: Any]
        json.removeValue(forKey: "variants"); json.removeValue(forKey: "variantIndex")
        let decoded = try JSONDecoder().decode(Workout.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.variants.isEmpty && decoded.variantIndex == nil)
    }

    @Test func stepProgressionAndAlternateStart() {
        let row = Step(type: .reps, movement: "Row", value: 42, unit: "cal", startOffset: 0, progression: 2, alternateValue: 30)
        #expect(row.amount(forSet: 0) == 42)
        #expect(row.amount(forSet: 3) == 48)
        #expect(row.amount(forSet: 0, useAlternate: true) == 30)
        #expect(row.amount(forSet: 2, useAlternate: true) == 34)
        #expect(row.resolved(forSet: 1).value == 44)
        let plain = Step(type: .reps, movement: "Burpees", value: 10)
        #expect(!plain.isProgressive)
        #expect(plain.amount(forSet: 5) == 10)
    }

    @Test func oldStepsWithoutNewFieldsStillDecode() throws {
        let json = #"{"id":"\#(UUID().uuidString)","type":"reps","movement":"Row","value":20,"unit":"cal"}"#
        let step = try JSONDecoder().decode(Step.self, from: Data(json.utf8))
        #expect(step.startOffset == nil && step.progression == nil && step.alternateValue == nil)
    }

    @Test func scoreTextCountsSetsAndPartial() {
        let done = SetResult(setIndex: 0, completionTime: 250, interval: 300)
        let done2 = SetResult(setIndex: 1, completionTime: 280, interval: 300)
        let failed = SetResult(setIndex: 2, completionTime: nil, interval: 300, partial: PartialScore(movement: "Row", done: 40, target: 46, unit: "cal"))
        #expect(EveryXSummary(results: [done, done2], totalSets: 2).scoreText == "2 sets")
        #expect(EveryXSummary(results: [done, done2, failed], totalSets: 3).scoreText == "2 sets + 40 cal Row")
    }

    @Test func intervalsAcceptUntimedBlocks() {
        let repsOnly = Workout(name: "I", format: .intervals, steps: [step(.reps, value: 10)])
        #expect((try? repsOnly.validate()) != nil)
        let timed = Workout(name: "I", format: .intervals, steps: [step(.time, value: 30)])
        #expect((try? timed.validate()) != nil)
    }

    @Test func intervalSecondsSurvivesJSON() throws {
        let workout = Workout(name: "Every 5:00", format: .emom, steps: [step(.reps, value: 15)], rounds: 6, intervalSeconds: 300)
        let decoded = try JSONDecoder().decode(Workout.self, from: JSONEncoder().encode(workout))
        #expect(decoded.intervalSeconds == 300)
    }

    @Test func workoutRoundTripsThroughJSON() throws {
        let workout = Workout(
            name: "Murph", format: .forTime, sport: "crossfit",
            steps: [step(.distance, value: 1600)], source: .photoImport
        )
        let data = try JSONEncoder().encode(workout)
        let decoded = try JSONDecoder().decode(Workout.self, from: data)
        #expect(decoded == workout)
    }
}

@Suite struct PaceTests {
    @Test func paceInSecondsPerKilometer() {
        #expect(Pace.secondsPerKilometer(distanceMeters: 1000, duration: 300) == 300)
        #expect(Pace.secondsPerKilometer(distanceMeters: 500, duration: 150) == 300)
    }

    @Test func speedInKilometersPerHour() {
        #expect(Pace.kilometersPerHour(distanceMeters: 1000, duration: 360) == 10)
    }

    @Test func zeroInputsGiveNil() {
        #expect(Pace.secondsPerKilometer(distanceMeters: 0, duration: 10) == nil)
        #expect(Pace.kilometersPerHour(distanceMeters: 100, duration: 0) == nil)
    }
}

@Suite struct GuidanceCueTests {
    @Test func cuesAreComparable() {
        #expect(GuidanceCue.countdownTick(3) == .countdownTick(3))
        #expect(GuidanceCue.countdownTick(3) != .countdownTick(2))
        #expect(GuidanceCue.go != .blockEnd)
    }
}

@Suite struct EveryXSummaryTests {
    private func result(_ index: Int, _ time: TimeInterval?) -> SetResult {
        SetResult(setIndex: index, completionTime: time, interval: 300)
    }

    @Test func computesAverageBestWorstAndSpread() {
        let summary = EveryXSummary(results: [result(0, 195), result(1, 190), result(2, 202), result(3, 205)], totalSets: 4)
        #expect(summary.completedCount == 4)
        #expect(summary.bestTime == 190)
        #expect(summary.worstTime == 205)
        #expect(summary.spread == 15)
        #expect(summary.averageTime == 198)
    }

    @Test func unfinishedSetsAreIgnoredInStats() {
        let summary = EveryXSummary(results: [result(0, 200), result(1, nil)], totalSets: 2)
        #expect(summary.completedCount == 1)
        #expect(summary.bestTime == 200)
    }

    @Test func noCompletedSetGivesNoStats() {
        let summary = EveryXSummary(results: [result(0, nil)], totalSets: 1)
        #expect(summary.averageTime == nil)
        #expect(summary.spread == nil)
    }

    @Test func restIsTheTimeSavedOnTheInterval() {
        #expect(result(0, 195).rest == 105)
        #expect(result(0, nil).rest == nil)
        #expect(result(0, 400).rest == 0)
    }
}

@Suite struct SessionRecordTests {
    private let workout = Workout(name: "DARK ZONE", format: .emom, steps: [Step(type: .reps, movement: "Row", value: 20)], rounds: 6, intervalSeconds: 300)

    @Test func summaryExistsOnlyWithSetResults() {
        let plain = SessionRecord(workout: workout, startedAt: Date(), duration: 600)
        #expect(plain.summary == nil)
        let withSets = SessionRecord(
            workout: workout, startedAt: Date(), duration: 1800,
            setResults: [SetResult(setIndex: 0, completionTime: 190, interval: 300), SetResult(setIndex: 1, completionTime: nil, interval: 300)]
        )
        #expect(withSets.completedSets == 1)
        #expect(withSets.summary?.totalSets == 6)
        #expect(withSets.summary?.bestTime == 190)
    }

    @Test func recordRoundTripsThroughJSON() throws {
        let record = SessionRecord(workout: workout, startedAt: Date(timeIntervalSince1970: 1_700_000_000), duration: 900, roundsCompleted: 3)
        let decoded = try JSONDecoder().decode(SessionRecord.self, from: JSONEncoder().encode(record))
        #expect(decoded == record)
    }
}

@Suite struct FormattingTests {
    @Test func shortTimeRoundsDownOrUp() {
        #expect(TimeFormat.short(253.4) == "4:13")
        #expect(TimeFormat.short(252.2, roundingUp: true) == "4:13")
        #expect(TimeFormat.short(-3) == "0:00")
        #expect(TimeFormat.short(1800) == "30:00")
    }

    @Test func stepLinesAreReadable() {
        #expect(StepFormat.line(for: Step(type: .reps, movement: "Burpees Over Row", value: 15)) == "15 Burpees Over Row")
        #expect(StepFormat.line(for: Step(type: .reps, movement: "Row", value: 20, unit: "cal", notes: "H/F : 20/16")) == "20 cal Row — H/F : 20/16")
        #expect(StepFormat.line(for: Step(type: .reps, movement: "Row", value: 20, unit: "cal", notes: "H/F : 20/16"), includeNotes: false) == "20 cal Row")
        #expect(StepFormat.line(for: Step(type: .distance, movement: "Run", value: 400, unit: "m")) == "400 m Run")
    }

    @Test func recapHeadersDescribeEachFormat() {
        let step = Step(type: .reps, movement: "Squats", value: 10)
        let emom = Workout(name: "E", format: .emom, steps: [step], rounds: 6, intervalSeconds: 300)
        #expect(emom.recapHeader == "EVERY 5:00 × 6 SETS")
        #expect(Workout(name: "A", format: .amrap, steps: [step], capTime: 720).recapHeader == "AMRAP 12 MIN")
        #expect(Workout(name: "F", format: .forTime, steps: [step]).recapHeader == "FOR TIME")
        #expect(Workout(name: "F", format: .forTime, steps: [step], capTime: 600).recapHeader == "FOR TIME · CAP 10 MIN")
        #expect(Workout(name: "I", format: .intervals, steps: [step], rounds: 4).recapHeader == "FRACTIONNÉ · 4 TOURS")
    }

    @Test func everyXExplanationMentionsTotalAndUnfinishedSets() {
        let emom = Workout(name: "E", format: .emom, steps: [Step(type: .reps, movement: "Row", value: 15)], rounds: 6, intervalSeconds: 300)
        #expect(emom.everyXExplanation.contains("toutes les 5:00"))
        #expect(emom.everyXExplanation.contains("30:00 au total"))
        #expect(emom.everyXExplanation.contains("noté non fini"))
        #expect(emom.recapFootnote == emom.everyXExplanation)
        #expect(Workout(name: "F", format: .forTime, steps: []).recapFootnote == nil)
    }

    @Test func defaultIntervalIsSixtySeconds() {
        #expect(Workout(name: "E", format: .emom).effectiveInterval == 60)
        #expect(Workout(name: "E", format: .emom, intervalSeconds: -5).effectiveInterval == 60)
        // Sans nombre de sets, un Every X est « jusqu'à l'échec » (plafond de sécurité) ; les autres formats comptent 1 tour.
        #expect(Workout(name: "E", format: .emom).setCount == Workout.openEndedSetCap)
        #expect(Workout(name: "I", format: .intervals).setCount == 1)
    }

    @Test func formatLabelsAreShort() {
        #expect(Workout(name: "A", format: .forTime).formatLabel == "For Time")
        #expect(Workout(name: "A", format: .amrap).formatLabel == "AMRAP")
        #expect(Workout(name: "A", format: .intervals).formatLabel == "Intervals")
        #expect(Workout(name: "A", format: .emom).formatLabel == "Every X")
    }

    @Test func recapLinesHideNotes() {
        let workout = Workout(name: "E", format: .emom, steps: [Step(type: .reps, movement: "Row", value: 20, unit: "cal", notes: "H/F : 20/16")])
        #expect(workout.recapLines == ["20 cal Row"])
    }
}

@Suite struct ConsentTests {
    @Test func consentTypesUseServerNames() {
        #expect(ConsentType.aiPhotoImport.rawValue == "ai_photo_import")
        #expect(ConsentType.analytics.rawValue == "analytics")
        #expect(ConsentType.aiPhotoImport.currentVersion.isEmpty == false)
    }
}

@Suite struct AnalyticsEventTests {
    @Test func eventsCarryOnlyFormatsAndNumbers() {
        let started = AnalyticsEvent.workoutStarted(format: .emom, source: .photoImport)
        #expect(started.name == "workout_started")
        #expect(started.parameters == ["format": "emom", "source": "photoImport"])

        let finished = AnalyticsEvent.workoutFinished(format: .emom, durationMinutes: 30, completedSets: 5)
        #expect(finished.parameters == ["format": "emom", "duration_minutes": "30", "completed_sets": "5"])
        #expect(AnalyticsEvent.workoutFinished(format: .forTime, durationMinutes: 9, completedSets: nil).parameters["completed_sets"] == nil)
        #expect(AnalyticsEvent.photoImportConfirmed(format: .amrap).parameters == ["format": "amrap"])
    }

    @Test func noAnalyticsDoesNothing() {
        NoAnalytics().track(.appLaunched)   // ne doit pas planter
        #expect(AnalyticsEvent.appLaunched.parameters.isEmpty)
        #expect(AnalyticsEvent.photoImportOpened.name == "photo_import_opened")
    }
}

@Suite struct HeartRateTests {
    @Test func parsesAOneByteMeasurement() {
        #expect(HeartRateParser.bpm(from: Data([0x00, 142])) == 142)
    }

    @Test func parsesATwoBytesMeasurement() {
        #expect(HeartRateParser.bpm(from: Data([0x01, 0xB4, 0x00])) == 180)   // 0x00B4 = 180
    }

    @Test func ignoresMalformedOrImpossibleValues() {
        #expect(HeartRateParser.bpm(from: Data()) == nil)
        #expect(HeartRateParser.bpm(from: Data([0x00])) == nil)
        #expect(HeartRateParser.bpm(from: Data([0x01, 0x80])) == nil)
        #expect(HeartRateParser.bpm(from: Data([0x00, 0])) == nil)        // pas de contact
        #expect(HeartRateParser.bpm(from: Data([0x00, 255])) == nil)
    }

    @Test func statsOverAWholeSessionAndOverASet() {
        let samples = [HRSample(t: 0, bpm: 100), HRSample(t: 10, bpm: 140), HRSample(t: 20, bpm: 180), HRSample(t: 300, bpm: 120)]
        let all = HeartRateStats(samples: samples)
        #expect(all?.average == 135)
        #expect(all?.maximum == 180)
        #expect(all?.minimum == 100)
        let firstSet = HeartRateStats(samples: samples, from: 0, to: 300)
        #expect(firstSet?.average == 140)
        #expect(HeartRateStats(samples: samples, from: 400, to: 500) == nil)
        #expect(HeartRateStats(samples: []) == nil)
    }

    @Test func oldSessionsWithoutHeartRateStillDecode() throws {
        // Fichier enregistré avant l'ajout de la FC : ne doit surtout pas être considéré comme corrompu.
        let workout = Workout(name: "Fran", format: .forTime, steps: [Step(type: .reps, movement: "Thrusters", value: 21)])
        let record = SessionRecord(workout: workout, startedAt: Date(timeIntervalSince1970: 1_700_000_000), duration: 500)
        var object = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(record)) as? [String: Any])
        object.removeValue(forKey: "hrSamples")
        let old = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(SessionRecord.self, from: old)
        #expect(decoded.hrSamples.isEmpty)
        #expect(decoded.id == record.id)
    }

    @Test func heartRateSamplesSurviveJSON() throws {
        let workout = Workout(name: "Fran", format: .forTime, steps: [Step(type: .reps, movement: "Thrusters", value: 21)])
        let record = SessionRecord(workout: workout, startedAt: Date(timeIntervalSince1970: 1), duration: 60, hrSamples: [HRSample(t: 1, bpm: 120)])
        let decoded = try JSONDecoder().decode(SessionRecord.self, from: JSONEncoder().encode(record))
        #expect(decoded.hrSamples == [HRSample(t: 1, bpm: 120)])
    }
}

@Suite struct PM5ParserTests {
    @Test func generalStatusGivesTimeAndDistance() throws {
        // 12,34 s = 1234 = 0x0004D2 ; 567,8 m = 5678 = 0x00162E
        var frame: [UInt8] = [0xD2, 0x04, 0x00, 0x2E, 0x16, 0x00]
        frame += [UInt8](repeating: 0, count: 13)             // 19 octets au total
        let reading = try #require(PM5Parser.generalStatus(Data(frame), into: ErgReading()))
        #expect(abs((reading.elapsed ?? 0) - 12.34) < 0.001)
        #expect(abs((reading.distanceMeters ?? 0) - 567.8) < 0.001)
    }

    @Test func additionalStatus1GivesStrokeRateHeartRateAndPace() throws {
        // allure 123,45 s = 12345 = 0x3039
        var frame: [UInt8] = [0, 0, 0, 0, 0, 24, 148, 0x39, 0x30]
        frame += [UInt8](repeating: 0, count: 8)              // 17 octets
        let reading = try #require(PM5Parser.additionalStatus1(Data(frame), into: ErgReading()))
        #expect(reading.strokeRate == 24)
        #expect(reading.heartRate == 148)
        #expect(abs((reading.paceSecondsPer500m ?? 0) - 123.45) < 0.001)
    }

    @Test func anInvalidHeartRateIsIgnored() throws {
        var frame: [UInt8] = [0, 0, 0, 0, 0, 24, 255, 0, 0]
        frame += [UInt8](repeating: 0, count: 8)
        let reading = try #require(PM5Parser.additionalStatus1(Data(frame), into: ErgReading(heartRate: 100)))
        #expect(reading.heartRate == nil)
        #expect(reading.paceSecondsPer500m == nil)            // allure 0 = pas encore d'allure
    }

    @Test func additionalStatus2GivesTotalCalories() throws {
        // 250 cal = 0x00FA aux octets 6 et 7
        var frame: [UInt8] = [0, 0, 0, 1, 0, 0, 0xFA, 0x00]
        frame += [UInt8](repeating: 0, count: 12)             // 20 octets
        let reading = try #require(PM5Parser.additionalStatus2(Data(frame), into: ErgReading()))
        #expect(reading.calories == 250)
    }

    @Test func messagesAreMergedIntoTheSameReading() throws {
        var reading = ErgReading()
        reading = try #require(PM5Parser.additionalStatus2(Data([0, 0, 0, 0, 0, 0, 12, 0, 0, 0]), into: reading))
        reading = try #require(PM5Parser.generalStatus(Data([0, 0, 0, 0xE8, 0x03, 0]), into: reading))   // 100,0 m
        #expect(reading.calories == 12)
        #expect(abs((reading.distanceMeters ?? 0) - 100) < 0.001)
    }

    @Test func tooShortFramesAreRejected() {
        #expect(PM5Parser.generalStatus(Data([1, 2, 3]), into: ErgReading()) == nil)
        #expect(PM5Parser.additionalStatus1(Data([1, 2, 3, 4]), into: ErgReading()) == nil)
        #expect(PM5Parser.additionalStatus2(Data([1, 2, 3, 4, 5, 6, 7]), into: ErgReading()) == nil)
    }
}

@Suite struct ErgMachineTests {
    @Test func machineTypesFromTheMonitor() {
        #expect(ErgMachine(typeCode: 0) == .row)
        #expect(ErgMachine(typeCode: 224) == .row)
        #expect(ErgMachine(typeCode: 128) == .ski)
        #expect(ErgMachine(typeCode: 225) == .ski)
        #expect(ErgMachine(typeCode: 192) == .bike)
        #expect(ErgMachine(typeCode: 226) == .bike)
        #expect(ErgMachine(typeCode: 64) == nil)           // dynamomètre : pas une machine d'entraînement
    }

    @Test func machineFromMovementName() {
        #expect(ErgMachine.machine(forMovement: "Row - Sprint") == .row)
        #expect(ErgMachine.machine(forMovement: "SkiErg") == .ski)
        #expect(ErgMachine.machine(forMovement: "Bike") == .bike)
        #expect(ErgMachine.machine(forMovement: "Run") == nil)
        #expect(ErgMachine.machine(forMovement: "Pull-ups") == nil)
    }

    @Test func strokeDataGivesPowerAndCalorieRate() throws {
        // 210 W = 0x00D2 ; 820 cal/h = 0x0334
        let frame: [UInt8] = [0, 0, 0, 0xD2, 0x00, 0x34, 0x03, 0, 0] + [UInt8](repeating: 0, count: 9)
        let reading = try #require(PM5Parser.additionalStrokeData(Data(frame), into: ErgReading()))
        #expect(reading.powerWatts == 210)
        #expect(reading.caloriesPerHour == 820)
        #expect(PM5Parser.additionalStrokeData(Data([1, 2, 3]), into: ErgReading()) == nil)
    }

    @Test func additionalStatus1AnnouncesTheMachineType() throws {
        var frame = [UInt8](repeating: 0, count: 17)
        frame[16] = 128                                   // SkiErg
        let reading = try #require(PM5Parser.additionalStatus1(Data(frame), into: ErgReading()))
        #expect(reading.machine == .ski)
    }
}

@Suite struct ErgStepTrackerTests {
    @Test func countsCaloriesAndDistanceSinceTheStartOfTheStep() {
        var tracker = ErgStepTracker()
        tracker.begin(with: ErgReading(distanceMeters: 1000, calories: 100), at: 0)
        let now = ErgReading(distanceMeters: 1250, calories: 112)
        #expect(tracker.calories(for: now) == 12)
        #expect(tracker.distance(for: now) == 250)
    }

    @Test func averagesAtTheEndOfTheStep() {
        var tracker = ErgStepTracker()
        tracker.begin(with: ErgReading(distanceMeters: 0, calories: 0), at: 100)
        for watts in [200, 220, 240] { tracker.observe(ErgReading(distanceMeters: 100, calories: 5, powerWatts: watts)) }
        let end = ErgReading(distanceMeters: 500, calories: 20, powerWatts: 230)
        let metrics = tracker.metrics(for: end, at: 190)               // 90 s sur l'étape
        #expect(metrics?.calories == 20)
        #expect(metrics?.distanceMeters == 500)
        #expect(metrics?.avgWatts == 220)                              // moyenne de 200, 220, 240
        #expect(abs((metrics?.avgPaceSecondsPer500m ?? 0) - 90) < 0.001)   // 500 m en 90 s
        #expect(metrics?.avgCaloriesPerHour == 800)                    // 20 cal en 90 s
    }

    @Test func aMonitorCounterResetRestartsFromZero() {
        var tracker = ErgStepTracker()
        tracker.begin(with: ErgReading(calories: 500), at: 0)
        tracker.observe(ErgReading(calories: 3))
        #expect(tracker.calories(for: ErgReading(calories: 15)) == 12)
    }

    @Test func nothingMeasuredGivesNoMetrics() {
        var tracker = ErgStepTracker()
        tracker.begin(with: nil, at: 0)
        #expect(tracker.metrics(for: nil, at: 30) == nil)
    }

    @Test func stepSplitsKeepTheirMetricsAndOldOnesStillDecode() throws {
        let split = StepSplit(stepIndex: 0, movement: "Row", duration: 53, metrics: StepMetrics(calories: 12, avgWatts: 210))
        let decoded = try JSONDecoder().decode(StepSplit.self, from: JSONEncoder().encode(split))
        #expect(decoded.calories == 12)
        #expect(decoded.avgWatts == 210)
        let old = Data(#"{"stepIndex":0,"movement":"Row","duration":53}"#.utf8)   // enregistré avant les mesures
        #expect(try JSONDecoder().decode(StepSplit.self, from: old).calories == nil)
    }
}


@Suite struct WearableTests {
    private func state(metrics: [WatchMetric] = []) -> WatchState {
        WatchState(setIndex: 2, setCount: 6, stepIndex: 1, stepCount: 3, stepTitle: "Row 500 m",
                   remaining: 183, duration: 300, resting: false, isPaused: false, metrics: metrics)
    }

    @Test func messageContainsEveryField() {
        let message = state(metrics: [WatchMetric(label: "CAL", value: "12")]).message
        #expect(message["type"] as? String == "workout_state")
        #expect(message["mode"] as? String == "everyx")
        #expect(message["setIndex"] as? Int == 2)
        #expect(message["setCount"] as? Int == 6)
        #expect(message["stepIndex"] as? Int == 1)
        #expect(message["stepTitle"] as? String == "Row 500 m")
        #expect(message["remaining"] as? Int == 183)
        #expect(message["resting"] as? Bool == false)
        let metrics = message["metrics"] as? [[String: String]]
        #expect(metrics == [["l": "CAL", "v": "12"]])
    }

    @Test func metricsAreLimitedToThree() {
        let many = (1...5).map { WatchMetric(label: "M\($0)", value: "\($0)") }
        #expect(state(metrics: many).metrics.count == 3)
    }

    @Test func negativeTimesAreClampedToZero() {
        let value = WatchState(setIndex: 1, setCount: 1, stepIndex: 1, stepCount: 1, stepTitle: "",
                               remaining: -4, duration: -1, resting: false, isPaused: false, metrics: [])
        #expect(value.remaining == 0)
        #expect(value.duration == 0)
    }

    @Test func actionsAreDecodedFromWatchMessages() {
        #expect(WatchAction(message: ["type": "user_action", "action": "step_done"]) == .stepDone)
        #expect(WatchAction(message: ["type": "user_action", "action": "undo"]) == .undo)
        #expect(WatchAction(message: ["type": "user_action", "action": "pause"]) == .pause)
    }

    @Test func unknownMessagesAreIgnored() {
        #expect(WatchAction(message: ["type": "user_action", "action": "next_block"]) == nil)
        #expect(WatchAction(message: ["type": "workout_state"]) == nil)
        #expect(WatchAction(message: [:]) == nil)
    }
}


@Suite struct MovementTotalsTests {
    private let workout = Workout(
        name: "DARK ZONE", format: .emom,
        steps: [
            Step(type: .reps, movement: "Row - Sprint", value: 12, unit: "cal"),
            Step(type: .reps, movement: "Burpees Over Row", value: 15),
        ],
        rounds: 2, intervalSeconds: 180
    )

    private func summary(_ results: [SetResult]) -> EveryXSummary { EveryXSummary(results: results, totalSets: 2) }

    private func rowSplit(_ duration: TimeInterval, calories: Int?, distance: Double?, watts: Int?, pace: Double?) -> StepSplit {
        StepSplit(stepIndex: 0, movement: "Row - Sprint", duration: duration,
                  metrics: StepMetrics(calories: calories, distanceMeters: distance, avgWatts: watts, avgPaceSecondsPer500m: pace, avgCaloriesPerHour: nil))
    }

    @Test func totalWorkTimeAddsEverySplit() {
        let result = SetResult(setIndex: 0, splits: [
            StepSplit(stepIndex: 0, movement: "Row - Sprint", duration: 22),
            StepSplit(stepIndex: 1, movement: "Burpees Over Row", duration: 20),
        ], completionTime: 42, interval: 180)
        let second = SetResult(setIndex: 1, splits: [StepSplit(stepIndex: 0, movement: "Row - Sprint", duration: 30)], completionTime: nil, interval: 180)
        #expect(summary([result, second]).totalWorkTime == 72)
    }

    @Test func burpeesAreCountedInRepsAndTime() {
        let sets = (0..<2).map {
            SetResult(setIndex: $0, splits: [StepSplit(stepIndex: 1, movement: "Burpees Over Row", duration: 20)], completionTime: 40, interval: 180)
        }
        let totals = summary(sets).movementTotals(for: workout)
        #expect(totals.count == 1)
        #expect(totals[0].reps == 30)
        #expect(totals[0].duration == 40)
        #expect(totals[0].occurrences == 2)
        #expect(totals[0].machine == nil)
        #expect(totals[0].calories == nil)
    }

    @Test func rowerSubtotalUsesMeasuresWithWeightedPace() {
        let first = SetResult(setIndex: 0, splits: [rowSplit(20, calories: 12, distance: 100, watts: 400, pace: 100)], completionTime: 20, interval: 180)
        let second = SetResult(setIndex: 1, splits: [rowSplit(40, calories: 13, distance: 300, watts: 500, pace: 120)], completionTime: 40, interval: 180)
        let row = summary([first, second]).movementTotals(for: workout)[0]
        #expect(row.machine == .row)
        #expect(row.calories == 25)
        #expect(row.distanceMeters == 400)
        #expect(row.reps == nil)
        // (100×100 + 120×300) / 400 = 115 ; (400×20 + 500×40) / 60 ≈ 467
        #expect(row.avgPaceSecondsPer500m == 115)
        #expect(row.avgWatts == 467)
    }

    @Test func caloriesFallBackToTheStepTargetWithoutErg() {
        let set = SetResult(setIndex: 0, splits: [StepSplit(stepIndex: 0, movement: "Row - Sprint", duration: 25)], completionTime: 25, interval: 180)
        let row = summary([set]).movementTotals(for: workout)[0]
        #expect(row.calories == 12)
        #expect(row.avgPaceSecondsPer500m == nil)
        #expect(row.avgWatts == nil)
    }

    @Test func emptySummaryHasNoTotals() {
        #expect(summary([]).movementTotals(for: workout).isEmpty)
        #expect(summary([]).totalWorkTime == 0)
    }
}


@Suite struct CSAFETests {
    @Test func resetFrameIsStartResetChecksumStop() {
        #expect(CSAFE.resetFrame == Data([0xF1, 0x81, 0x81, 0xF2]))
    }

    @Test func frameChecksumIsTheXorOfTheContent() {
        #expect(CSAFE.frame([0x01, 0x02]) == Data([0xF1, 0x01, 0x02, 0x03, 0xF2]))
    }
}

@Suite struct MultiPartWorkoutTests {
    private func hyrox() -> Workout {
        Workout(
            name: "HYROX",
            format: .amrap,
            steps: [Step(type: .reps, movement: "Bike", value: 10, unit: "cal")],
            capTime: 900,
            followingParts: [
                .rest(seconds: 180),
                WorkoutPart(title: "AMRAP 15'", format: .amrap, steps: [Step(type: .reps, movement: "Row", value: 10, unit: "cal")], capTime: 900),
            ]
        )
    }

    @Test func listsAllPartsInOrder() {
        let workout = hyrox()
        #expect(workout.isMultiPart)
        #expect(workout.parts.count == 3)
        #expect(workout.parts[1].isRest)
        #expect(!workout.parts[0].isRest)
    }

    @Test func singlePartKeepsOnlyThatPart() {
        let rest = hyrox().singlePart(at: 1)
        #expect(rest.format == .intervals)
        #expect(rest.steps[0].value == 180)
        #expect(!rest.isMultiPart)
        let second = hyrox().singlePart(at: 2)
        #expect(second.capTime == 900)
        #expect(second.steps[0].movement == "Row")
        #expect(hyrox().singlePart(at: 0).steps[0].movement == "Bike")
    }

    @Test func recapHasOneSectionPerPart() {
        let sections = hyrox().recapSections
        #expect(sections.map(\.header) == ["AMRAP 15 MIN", "REPOS 3 MIN", "AMRAP 15 MIN"])
        #expect(sections[1].lines.isEmpty)
        #expect(sections[2].lines == ["10 cal Row"])
    }

    @Test func aSimpleWorkoutHasASingleSection() {
        let simple = Workout(name: "F", format: .forTime, steps: [Step(type: .reps, movement: "Burpees", value: 5)])
        #expect(simple.parts.count == 1)
        #expect(simple.recapSections.count == 1)
    }

    @Test func oldWorkoutsWithoutPartsStillDecode() throws {
        let data = try JSONEncoder().encode(Workout(name: "Old", format: .forTime, steps: [Step(type: .reps, movement: "Burpees", value: 5)]))
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "followingParts")
        let stripped = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(Workout.self, from: stripped)
        #expect(decoded.followingParts.isEmpty)
    }

    @Test func multiPartWorkoutRoundTrips() throws {
        let workout = hyrox()
        let decoded = try JSONDecoder().decode(Workout.self, from: JSONEncoder().encode(workout))
        #expect(decoded == workout)
    }

    @Test func validationChecksEveryPart() {
        var workout = hyrox()
        workout.followingParts[1].capTime = nil // AMRAP sans durée
        #expect(throws: DomainError.self) { try workout.validate() }
        #expect(throws: Never.self) { try hyrox().validate() }
    }
}

@Suite struct IntensityTests {
    // Profil de Dams : 15 km en 1h25, 5 km en 23 min.
    private let profile = RunnerProfile(fiveKSeconds: 23 * 60, fifteenKSeconds: 85 * 60)

    @Test func vmaIsEstimatedFromTheFiveKilometers() throws {
        let vma = try #require(profile.vma)
        #expect(abs(vma - 14.18) < 0.02)
    }

    @Test func enteredVmaWinsOverTheEstimate() {
        let direct = RunnerProfile(vmaKmh: 15.5, fiveKSeconds: 23 * 60)
        #expect(direct.vma == 15.5)
    }

    @Test func noRecordMeansNoTarget() {
        #expect(RunnerProfile().vma == nil)
        #expect(RunnerProfile().targetPace(for: Intensity(reference: .speed15k, percent: 95)) == nil)
    }

    @Test func paceAt95And105PercentOfTheFifteenKilometerSpeed() throws {
        let slow = try #require(profile.targetPace(for: Intensity(reference: .speed15k, percent: 95)))
        let fast = try #require(profile.targetPace(for: Intensity(reference: .speed15k, percent: 105)))
        #expect(Int(slow.rounded()) == 358) // 5:58/km
        #expect(Int(fast.rounded()) == 324) // 5:24/km
    }

    @Test func durationOfEightHundredMetersAtNinetyFivePercent() throws {
        let seconds = try #require(profile.duration(distanceMeters: 800, intensity: Intensity(reference: .speed15k, percent: 95)))
        #expect(Int(seconds.rounded()) == 286) // 4:46
    }

    @Test func speedAtNinetyPercentOfTheVma() throws {
        let speed = try #require(profile.targetSpeed(for: Intensity(reference: .vma, percent: 90)))
        #expect(abs(speed - 12.76) < 0.05)
    }

    @Test func stepDistanceIsConvertedToMeters() {
        #expect(Step(type: .distance, movement: "Run", value: 1.5, unit: "km").distanceMeters == 1500)
        #expect(Step(type: .distance, movement: "Run", value: 400, unit: "m").distanceMeters == 400)
        #expect(Step(type: .reps, movement: "Burpees", value: 5).distanceMeters == nil)
    }

    @Test func linesShowIntensityAndRestRule() {
        let run = Step(type: .distance, movement: "Run", value: 800, unit: "m", intensity: Intensity(reference: .speed15k, percent: 95))
        #expect(StepFormat.line(for: run) == "800 m Run à 95 % allure 15 km")
        #expect(StepFormat.line(for: Step(type: .time, movement: "Repos", value: 0, restRule: .proportional(factor: 1))) == "Repos = temps de travail")
        #expect(StepFormat.line(for: Step(type: .time, movement: "Repos", value: 0, restRule: .proportional(factor: 0.5))) == "Repos = temps de travail × 0.5")
        #expect(StepFormat.line(for: Step(type: .time, movement: "Repos", value: 0, restRule: .manual)) == "Repos libre")
    }

    @Test func stepsWithNewFieldsRoundTripAndOldOnesStillDecode() throws {
        let step = Step(type: .distance, movement: "Run", value: 400, unit: "m", intensity: Intensity(reference: .vma, percent: 90), restRule: nil)
        #expect(try JSONDecoder().decode(Step.self, from: JSONEncoder().encode(step)) == step)
        let rest = Step(type: .time, movement: "Repos", value: 0, restRule: .proportional(factor: 2))
        #expect(try JSONDecoder().decode(Step.self, from: JSONEncoder().encode(rest)) == rest)
        let old = #"{"id":"6E6B1B1E-6C8E-4C8B-9F5B-7A3C9C0A1111","type":"reps","movement":"Burpees","value":5}"#
        let decoded = try JSONDecoder().decode(Step.self, from: Data(old.utf8))
        #expect(decoded.intensity == nil && decoded.restRule == nil)
    }
}

@Suite struct ConsistencyTests {
    private func seuilWorkout(set5: (Double, Double)) -> Workout {
        let splits: [(Double, Double)] = [(800, 200), (700, 300), (600, 400), (500, 500), set5, (300, 700), (200, 800)]
        var steps: [Step] = []
        for (index, split) in splits.enumerated() {
            steps.append(Step(type: .distance, movement: "Run", value: split.0, unit: "m", intensity: Intensity(reference: .speed15k, percent: 95)))
            steps.append(Step(type: .distance, movement: "Run", value: split.1, unit: "m", intensity: Intensity(reference: .speed15k, percent: 105)))
            if index < splits.count - 1 { steps.append(Step(type: .time, movement: "Repos", value: 60, unit: "s")) }
        }
        return Workout(name: "Seuil", format: .intervals, steps: steps, rounds: 1)
    }

    @Test func flagsTheSetThatDoesNotAddUp() {
        let warnings = seuilWorkout(set5: (400, 500)).consistencyWarnings
        #expect(warnings == ["Set 5 : 900 m au lieu de 1000 m — vérifie le tableau."])
    }

    @Test func noWarningWhenEverySetIsConsistent() {
        #expect(seuilWorkout(set5: (400, 600)).consistencyWarnings.isEmpty)
    }

    @Test func nothingToCompareWithFewerThanThreeSets() {
        let workout = Workout(name: "W", format: .intervals, steps: [
            Step(type: .distance, movement: "Run", value: 400, unit: "m"),
            Step(type: .time, movement: "Repos", value: 60),
            Step(type: .distance, movement: "Run", value: 800, unit: "m"),
        ])
        #expect(workout.consistencyWarnings.isEmpty)
    }

    @Test func repeatedPartInsertsRestBetweenRepetitions() {
        let part = WorkoutPart(format: .intervals, steps: [Step(type: .distance, movement: "Run", value: 200, unit: "m")], rounds: 5)
        let all = part.repeated(times: 4, restBetween: 120)
        #expect(all.count == 7)
        #expect(all.filter(\.isRest).count == 3)
        #expect(Set(all.map(\.id)).count == 7)
        #expect(part.repeated(times: 0).isEmpty)
    }
}

@Suite struct RecordTimeTests {
    @Test func parsesMinutesAndHours() {
        #expect(RecordTime.parse("23:00") == 1380)
        #expect(RecordTime.parse(" 1:25:00 ") == 5100)
        #expect(RecordTime.parse("48:30") == 2910)
    }

    @Test func rejectsInvalidInput() {
        #expect(RecordTime.parse("") == nil)
        #expect(RecordTime.parse("23") == nil)
        #expect(RecordTime.parse("23:75") == nil)
        #expect(RecordTime.parse("1:75:00") == nil)
        #expect(RecordTime.parse("ab:cd") == nil)
        #expect(RecordTime.parse("0:00") == nil)
    }

    @Test func formatsBackToTheSameText() {
        #expect(RecordTime.format(1380) == "23:00")
        #expect(RecordTime.format(5100) == "1:25:00")
        #expect(RecordTime.format(3599) == "59:59")
    }
}

@Suite struct RoundGroupsTests {
    private func burnFat() -> Workout {
        Workout(name: "Burn Fat", format: .forTime, steps: [
            Step(type: .distance, movement: "Ski", value: 600, unit: "m"),
            Step(type: .reps, movement: "Burpees", value: 4, repeatCount: 3),
            Step(type: .reps, movement: "Goblet squats", value: 6, repeatCount: 3),
            Step(type: .distance, movement: "Run", value: 300, unit: "m"),
        ])
    }

    @Test func withoutRepeatCountNothingIsExpanded() {
        let workout = Workout(name: "Fran", format: .forTime, steps: [Step(type: .reps, movement: "Thrusters", value: 21)])
        #expect(!workout.hasRepeatGroups)
        #expect(workout.expandedSteps.map(\.stepIndex) == [0])
    }

    @Test func groupIsRepeatedBetweenStartAndEnd() {
        let expanded = burnFat().expandedSteps
        #expect(burnFat().hasRepeatGroups)
        #expect(expanded.map(\.stepIndex) == [0, 1, 2, 1, 2, 1, 2, 3])
        #expect(expanded.map(\.round) == [nil, 1, 1, 2, 2, 3, 3, nil])
        #expect(expanded[1].roundCount == 3)
        #expect(expanded.map(\.isLastOfRound) == [true, false, true, false, true, false, true, true])
    }

    @Test func eachRoundIsItsOwnBlock() {
        let keys = burnFat().expandedSteps.map(\.blockKey)
        #expect(keys == [0, 1, 1, 2, 2, 3, 3, 4])
    }

    @Test func roundCountIsShownOnceInTheHeaderNotOnEachLine() {
        let workout = Workout(name: "Burn Fat", format: .forTime, steps: [
            Step(type: .reps, movement: "Burpees", value: 4, repeatCount: 10),
            Step(type: .reps, movement: "KB swings", value: 8, repeatCount: 10),
        ], capTime: 660)
        #expect(workout.recapHeader == "FOR TIME · CAP 11 MIN · 10 ROUNDS")
        #expect(workout.recapLines == ["4 Burpees", "8 KB swings"])
    }

    @Test func partnerTurnsAlternateBetweenTheTwoAthletes() {
        let first = PartnerTurn(round: 1, roundCount: 10)
        #expect(first.isMine && first.ordinal == 1 && first.total == 5)
        let second = PartnerTurn(round: 2, roundCount: 10)
        #expect(!second.isMine && second.ordinal == 1 && second.total == 5)
        let ninth = PartnerTurn(round: 9, roundCount: 10)
        #expect(ninth.isMine && ninth.ordinal == 5)
        #expect(PartnerTurn(round: 10, roundCount: 10).label == "PARTENAIRE 5/5")
        #expect(PartnerTurn(round: 1, roundCount: 3).total == 2) // 3 rounds : 2 pour toi, 1 pour lui
    }

    @Test func announcesPartnerWorkOnlyWhenWrittenExplicitly() {
        #expect(Workout.announcesPartnerWork("BURN FAT – You go, I go"))
        #expect(Workout.announcesPartnerWork("YOU GO, I GO"))
        #expect(!Workout.announcesPartnerWork("Burn Fat"))
    }

    @Test func replacingPartsRebuildsTheWorkoutAndDropsLevels() {
        var workout = burnFat()
        workout.followingParts = [WorkoutPart(title: "Repos", format: .intervals, steps: [Step(type: .time, movement: "Repos", value: 90)], rounds: 1)]
        workout.variants = [WorkoutVariant(label: "RX", format: .forTime, steps: workout.steps), WorkoutVariant(label: "Inter", format: .forTime, steps: workout.steps)]
        var parts = workout.parts
        parts[0].steps[1].repeatCount = 5
        parts[0].steps[2].repeatCount = 5
        parts[1].steps[0].value = 60
        let edited = workout.replacingParts(parts)
        #expect(edited.steps[1].repeatCount == 5)
        #expect(edited.followingParts.first?.steps.first?.value == 60)
        #expect(edited.variants.isEmpty)
        #expect(edited.expandedSteps.count == 1 + 2 * 5 + 1)
    }

    @Test func partnerModeSurvivesEncodingAndOldRecordsDecode() throws {
        var workout = burnFat()
        #expect(workout.partnerMode == nil)
        workout.partnerMode = true
        let decoded = try JSONDecoder().decode(Workout.self, from: JSONEncoder().encode(workout))
        #expect(decoded.partnerMode == true)
        #expect(decoded.singlePart(at: 0).partnerMode == true)
    }
}

