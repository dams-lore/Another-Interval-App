import Foundation
import Testing
import Domain
import Backend
import TestSupport
@testable import DataLayer

@Suite struct DataLayerTests {
    @Test func moduleNameIsStable() {
        #expect(DataLayer.moduleName == "DataLayer")
    }
}

@Suite struct WorkoutImportMapperTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func map(_ dto: WorkoutImportDTO) throws -> Workout {
        try WorkoutImportMapper.workout(from: dto, defaultName: "WOD 21/11/2026", now: now)
    }

    @Test func mapsAForTimeWorkout() throws {
        let dto = WorkoutImportDTO(name: "Fran", format: "for_time", steps: [
            .init(type: "reps", movement: "Thrusters", value: 21, weight: 43),
        ])
        let workout = try map(dto)
        #expect(workout.name == "Fran")
        #expect(workout.format == .forTime)
        #expect(workout.source == .photoImport)
        #expect(workout.steps.first?.weight == 43)
    }

    @Test func mapsAmrapCapTime() throws {
        let dto = WorkoutImportDTO(name: "Cindy", format: "amrap", capTime: 1200, steps: [
            .init(type: "reps", movement: "Pull-ups", value: 5),
        ])
        #expect(try map(dto).capTime == 1200)
    }

    @Test func convertsMinutesToSecondsForTimedSteps() throws {
        let dto = WorkoutImportDTO(name: "Tabata", format: "intervals", rounds: 8, steps: [
            .init(type: "time", movement: "Work", value: 2, unit: "min"),
            .init(type: "time", movement: "Rest", value: 30, unit: "s"),
        ])
        let workout = try map(dto)
        #expect(workout.steps[0].value == 120)
        #expect(workout.steps[0].unit == "s")
        #expect(workout.steps[1].value == 30)
        #expect(workout.rounds == 8)
    }

    @Test func mapsAnEveryFiveMinutesWorkout() throws {
        let dto = WorkoutImportDTO(name: "EMF RX", format: "emom", rounds: 6, intervalSeconds: 300, steps: [
            .init(type: "reps", movement: "Row", value: 20, unit: "cal"),
            .init(type: "reps", movement: "Burpees Over Row", value: 15),
        ])
        let workout = try map(dto)
        #expect(workout.format == .emom)
        #expect(workout.rounds == 6)
        #expect(workout.intervalSeconds == 300)
        #expect(workout.steps.count == 2)
    }

    @Test func mapsSeveralLevelsAsVariants() throws {
        func part(_ reps: Double) -> WorkoutImportDTO.PartDTO {
            .init(format: "intervals", rounds: 4, steps: [.init(type: "reps", movement: "Chest to bar", value: reps)])
        }
        let dto = WorkoutImportDTO(name: "Vaccin", format: "", steps: [], variants: [
            .init(label: "RX", parts: [part(10)]), .init(label: "Inter +", parts: [part(7)]), .init(label: "Inter", parts: [part(5)]),
        ])
        let workout = try WorkoutImportMapper.workout(from: dto, defaultName: "WOD", now: now)
        #expect(workout.variants.map(\.label) == ["RX", "Inter +", "Inter"])
        #expect(workout.steps[0].value == 10)                      // RX appliqué par défaut
        #expect(workout.selectingVariant(at: 2).steps[0].value == 5)
        try workout.validate()
    }

    @Test func partnerModeOnlyWhenYouGoIGoIsWritten() throws {
        let steps: [WorkoutImportDTO.StepDTO] = [.init(type: "reps", movement: "Burpees", value: 4)]
        let partner = try WorkoutImportMapper.workout(from: WorkoutImportDTO(name: "Burn Fat – You go, I go", format: "for_time", steps: steps), defaultName: "WOD", now: now)
        let solo = try WorkoutImportMapper.workout(from: WorkoutImportDTO(name: "Burn Fat", format: "for_time", steps: steps), defaultName: "WOD", now: now)
        #expect(partner.partnerMode == true)
        #expect(solo.partnerMode == nil)
    }

    @Test func mapsRepeatCountOnlyAboveOne() throws {
        let dto = WorkoutImportDTO(name: "Burn Fat", format: "for_time", steps: [
            .init(type: "distance", movement: "Ski", value: 600, unit: "m"),
            .init(type: "reps", movement: "Burpees", value: 4, repeatCount: 10),
            .init(type: "reps", movement: "KB swings", value: 8, repeatCount: 1),
        ])
        let workout = try WorkoutImportMapper.workout(from: dto, defaultName: "WOD", now: now)
        #expect(workout.steps[0].repeatCount == nil)
        #expect(workout.steps[1].repeatCount == 10)
        #expect(workout.steps[2].repeatCount == nil)
    }

    @Test func mapsProgressiveOpenEndedEveryX() throws {
        let dto = WorkoutImportDTO(name: "Dark Zone", format: "emom", rounds: nil, intervalSeconds: 300, steps: [
            .init(type: "reps", movement: "Row", value: 42, unit: "cal", startSeconds: 0, progression: 2, altValue: 30),
            .init(type: "reps", movement: "Burpees", value: 20, startSeconds: 180, progression: 2),
        ])
        let workout = try WorkoutImportMapper.workout(from: dto, defaultName: "WOD", now: Date(timeIntervalSince1970: 0))
        try workout.validate()
        #expect(workout.isOpenEnded)
        #expect(workout.steps[0].alternateValue == 30)
        #expect(workout.steps[0].progression == 2)
        #expect(workout.steps[1].startOffset == 180)
        #expect(workout.steps[1].alternateValue == nil)
    }

    @Test func untimedIntervalsAreValid() throws {
        let dto = WorkoutImportDTO(name: "Chipper", format: "intervals", rounds: 5, steps: [
            .init(type: "distance", movement: "Run", value: 400, unit: "m"),
            .init(type: "reps", movement: "Burpees", value: 15),
        ])
        try map(dto).validate()
    }

    @Test func missingNameFallsBackToTheDefault() throws {
        let dto = WorkoutImportDTO(name: "  ", format: "for_time", steps: [.init(type: "reps", movement: "Squats", value: 10)])
        #expect(try map(dto).name == "WOD 21/11/2026")
    }

    @Test func unknownFormatIsRejected() {
        let dto = WorkoutImportDTO(name: "X", format: "chipper", steps: [])
        #expect(throws: DomainError.self) { try map(dto) }
    }

    @Test func unknownStepTypeIsRejected() {
        let dto = WorkoutImportDTO(name: "X", format: "for_time", steps: [.init(type: "yoga", movement: "Pose", value: 1)])
        #expect(throws: DomainError.self) { try map(dto) }
    }

    @Test func nonPositiveCapAndRoundsAreDropped() throws {
        let dto = WorkoutImportDTO(name: "X", format: "for_time", capTime: 0, rounds: 0, steps: [.init(type: "reps", movement: "Squats", value: 10)])
        let workout = try map(dto)
        #expect(workout.capTime == nil)
        #expect(workout.rounds == nil)
    }

    // Cas n°1 du corpus (docs/wod-corpus/01-hyrox-you-go-i-go) : 2 AMRAP 15' séparés par 3' de repos.
    private static let hyroxJSON = #"""
{
  "name": "HYROX You Go, I Go",
  "parts": [
    {
      "title": "AMRAP 15'",
      "format": "amrap",
      "cap_time": 900,
      "rounds": null,
      "interval_seconds": null,
      "steps": [
        {
          "type": "reps",
          "movement": "Bike",
          "value": 10,
          "unit": "cal",
          "weight": null,
          "notes": "H/F : 8/10"
        },
        {
          "type": "reps",
          "movement": "Jump Lunges",
          "value": 20,
          "unit": null,
          "weight": null,
          "notes": null
        },
        {
          "type": "reps",
          "movement": "Shuttle Run",
          "value": 6,
          "unit": null,
          "weight": null,
          "notes": null
        },
        {
          "type": "distance",
          "movement": "One Arm KB Farmer Carry",
          "value": 10,
          "unit": "m",
          "weight": null,
          "notes": null
        }
      ]
    },
    {
      "title": "Repos",
      "format": "intervals",
      "cap_time": null,
      "rounds": 1,
      "interval_seconds": null,
      "steps": [
        {
          "type": "time",
          "movement": "Repos",
          "value": 180,
          "unit": "s",
          "weight": null,
          "notes": null
        }
      ]
    },
    {
      "title": "AMRAP 15'",
      "format": "amrap",
      "cap_time": 900,
      "rounds": null,
      "interval_seconds": null,
      "steps": [
        {
          "type": "reps",
          "movement": "Row",
          "value": 10,
          "unit": "cal",
          "weight": null,
          "notes": null
        },
        {
          "type": "reps",
          "movement": "Burpees Over Row",
          "value": 8,
          "unit": null,
          "weight": null,
          "notes": null
        },
        {
          "type": "reps",
          "movement": "KB Sumo Deadlift High Pull",
          "value": 10,
          "unit": null,
          "weight": null,
          "notes": null
        },
        {
          "type": "reps",
          "movement": "Wall Ball",
          "value": 10,
          "unit": null,
          "weight": null,
          "notes": null
        }
      ]
    }
  ]
}
"""#

    @Test func mapsTheHyroxYouGoIGoBoardIntoThreeParts() throws {
        let dto = try JSONDecoder().decode(WorkoutImportDTO.self, from: Data(Self.hyroxJSON.utf8))
        let workout = try map(dto)
        #expect(workout.name == "HYROX You Go, I Go")
        #expect(workout.parts.count == 3)
        #expect(workout.parts.map(\.format) == [.amrap, .intervals, .amrap])
        #expect(workout.capTime == 900)
        #expect(workout.steps.count == 4)
        #expect(workout.followingParts[0].isRest)
        #expect(workout.followingParts[0].steps[0].value == 180)
        #expect(workout.followingParts[1].capTime == 900)
        #expect(workout.followingParts[1].steps.map(\.movement) == ["Row", "Burpees Over Row", "KB Sumo Deadlift High Pull", "Wall Ball"])
        try workout.validate()
    }

    @Test func mapsIntensityAndProportionalRest() throws {
        let dto = WorkoutImportDTO(format: "intervals", steps: [], parts: [.init(format: "intervals", rounds: 10, steps: [
            .init(type: "distance", movement: "Run", value: 400, unit: "m", intensityReference: "speed15k", intensityPercent: 95),
            .init(type: "time", movement: "Repos", value: 0, unit: "s", restFactor: 1),
        ])])
        let workout = try map(dto)
        #expect(workout.rounds == 10)
        #expect(workout.steps[0].intensity == Intensity(reference: .speed15k, percent: 95))
        #expect(workout.steps[1].restRule == .proportional(factor: 1))
    }

    @Test func ignoresAnUnknownIntensityReference() throws {
        let dto = WorkoutImportDTO(format: "intervals", steps: [
            .init(type: "distance", movement: "Run", value: 400, unit: "m", intensityReference: "ftp", intensityPercent: 95),
        ])
        #expect(try map(dto).steps[0].intensity == nil)
    }

    @Test func decodesTheSnakeCaseIntensityFieldsFromTheAI() throws {
        let json = #"{"name":"VMA","parts":[{"format":"intervals","rounds":5,"steps":[{"type":"time","movement":"Run","value":300,"unit":"s","intensity_reference":"vma","intensity_percent":90},{"type":"time","movement":"Repos","value":0,"rest_factor":1}]}]}"#
        let dto = try JSONDecoder().decode(WorkoutImportDTO.self, from: Data(json.utf8))
        let workout = try map(dto)
        #expect(workout.steps[0].intensity == Intensity(reference: .vma, percent: 90))
        #expect(workout.steps[1].restRule == .proportional(factor: 1))
    }

    @Test func aFlatResponseStillMapsToASinglePartWorkout() throws {
        let dto = WorkoutImportDTO(name: "Cindy", format: "amrap", capTime: 1200, steps: [.init(type: "reps", movement: "Pull-ups", value: 5)])
        let workout = try map(dto)
        #expect(!workout.isMultiPart)
        #expect(workout.parts.count == 1)
    }

    @Test func rejectsAnUnknownPartFormat() {
        let dto = WorkoutImportDTO(format: "amrap", steps: [], parts: [.init(format: "chipper", steps: [.init(type: "reps", movement: "Burpees", value: 5)])])
        #expect(throws: DomainError.self) { try map(dto) }
    }
}

@Suite struct ImportErrorMappingTests {
    @Test func consentAndQuotaKeepTheirMeaning() {
        #expect(SupabaseWorkoutImportService.domainError(for: .consentRequired) == .consentRequired)
        #expect(SupabaseWorkoutImportService.domainError(for: .quotaExceeded) == .quotaExceeded)
        #expect(SupabaseWorkoutImportService.domainError(for: .notAuthenticated) == .notAuthenticated)
    }

    @Test func serverProblemsGiveReadableMessages() {
        #expect(SupabaseWorkoutImportService.domainError(for: .server("invalid_ai_output"))
                == .validation("L'IA n'a pas renvoyé une séance lisible. Essaie avec une photo plus nette."))
        let generic = SupabaseWorkoutImportService.domainError(for: .server("boom"))
        #expect(generic == .validation("Erreur du serveur (boom). Réessaie."))
        if case .validation = SupabaseWorkoutImportService.domainError(for: .disabled) {} else { Issue.record("attendu : validation") }
    }

    @Test func dateIsFormattedInFrench() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(SupabaseWorkoutImportService.dateString(date).count == 10)
    }
}

@Suite struct FileRepositoryTests {
    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("AnotherIntervalTests-\(UUID().uuidString)")
    }

    private func workout(_ name: String, updated: TimeInterval = 0) -> Workout {
        Workout(
            name: name, format: .forTime, steps: [Step(type: .reps, movement: "Squats", value: 10)],
            createdAt: Date(timeIntervalSince1970: updated), updatedAt: Date(timeIntervalSince1970: updated)
        )
    }

    @Test func savedWorkoutsSurviveARestart() async throws {
        let directory = makeDirectory()
        let first = FileWorkoutRepository(directory: directory)
        try await first.save(workout("Fran"))
        let second = FileWorkoutRepository(directory: directory)   // « redémarrage » : nouvelle instance
        let loaded = try await second.all()
        #expect(loaded.map(\.name) == ["Fran"])
    }

    @Test func savingTwiceUpdatesInsteadOfDuplicating() async throws {
        let repository = FileWorkoutRepository(directory: makeDirectory())
        var item = workout("Fran")
        try await repository.save(item)
        item.name = "Fran (RX)"
        try await repository.save(item)
        let loaded = try await repository.all()
        #expect(loaded.count == 1)
        #expect(loaded.first?.name == "Fran (RX)")
    }

    @Test func mostRecentWorkoutComesFirst() async throws {
        let repository = FileWorkoutRepository(directory: makeDirectory())
        try await repository.save(workout("Ancienne", updated: 100))
        try await repository.save(workout("Récente", updated: 200))
        #expect(try await repository.all().map(\.name) == ["Récente", "Ancienne"])
    }

    @Test func deletedWorkoutsDisappearFromTheList() async throws {
        let repository = FileWorkoutRepository(directory: makeDirectory())
        let item = workout("Fran")
        try await repository.save(item)
        try await repository.delete(id: item.id)
        #expect(try await repository.all().isEmpty)
    }

    @Test func sessionsAreStoredNewestFirst() async throws {
        let directory = makeDirectory()
        let repository = FileSessionRepository(directory: directory)
        let base = workout("DARK ZONE")
        try await repository.save(SessionRecord(workout: base, startedAt: Date(timeIntervalSince1970: 100), duration: 60))
        try await repository.save(SessionRecord(workout: base, startedAt: Date(timeIntervalSince1970: 200), duration: 90))
        let loaded = try await FileSessionRepository(directory: directory).all()
        #expect(loaded.map(\.duration) == [90, 60])
    }

    @Test func sessionResultsKeepTheirDetails() async throws {
        let repository = FileSessionRepository(directory: makeDirectory())
        let split = StepSplit(stepIndex: 0, movement: "Row", duration: 53)
        let result = SetResult(setIndex: 0, splits: [split], completionTime: 195, interval: 300)
        try await repository.save(SessionRecord(workout: workout("DARK ZONE"), startedAt: Date(timeIntervalSince1970: 1), duration: 300, setResults: [result]))
        let loaded = try await repository.all()
        #expect(loaded.first?.setResults == [result])
    }

    @Test func aCorruptFileIsSetAsideAndTheListStartsEmpty() async throws {
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("workouts.json")
        try Data("pas du json".utf8).write(to: file)
        let repository = FileWorkoutRepository(directory: directory)
        #expect(try await repository.all().isEmpty)
        #expect(FileManager.default.fileExists(atPath: file.appendingPathExtension("corrupt").path))
        try await repository.save(workout("Nouvelle"))       // on peut ré-écrire sans perdre l'ancien fichier
        #expect(try await repository.all().count == 1)
    }

    @Test func deleteSessionRemovesIt() async throws {
        let repository = FileSessionRepository(directory: makeDirectory())
        let record = SessionRecord(workout: workout("A"), startedAt: Date(), duration: 10)
        try await repository.save(record)
        try await repository.delete(id: record.id)
        #expect(try await repository.all().isEmpty)
    }
}
