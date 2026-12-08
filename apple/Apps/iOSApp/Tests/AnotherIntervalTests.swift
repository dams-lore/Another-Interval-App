import Foundation
import Testing
import Domain
import TestSupport
@testable import AnotherInterval

// RootView est une vue SwiftUI (isolée sur le MainActor) : les tests doivent l'être aussi.
@MainActor @Suite struct AnotherIntervalTests {
    private func makeStore(defaults: UserDefaults = UserDefaults(suiteName: "tests-\(UUID().uuidString)")!) -> LibraryStore {
        LibraryStore(workoutRepository: InMemoryWorkoutRepository(), sessionRepository: InMemorySessionRepository(), defaults: defaults)
    }

    @Test func rootViewCanBeCreated() {
        _ = RootView(store: makeStore(), profile: ProfileStore(defaults: UserDefaults(suiteName: "tests-\(UUID().uuidString)")!))
    }

    @Test func allDemoWorkoutsAreValid() throws {
        for workout in DemoWorkout.all {
            try workout.validate()
        }
    }

    @Test func demoWorkoutsAreSeededOnlyOnce() async {
        let defaults = UserDefaults(suiteName: "tests-\(UUID().uuidString)")!
        let store = makeStore(defaults: defaults)
        await store.load()
        #expect(store.workouts.count == DemoWorkout.all.count)
        await store.load()
        #expect(store.workouts.count == DemoWorkout.all.count)
    }

    @Test func savedAndDeletedWorkoutsAreReflected() async {
        let store = makeStore()
        await store.load()
        let imported = Workout(name: "Importée", format: .forTime, steps: [Step(type: .reps, movement: "Squats", value: 10)], source: .photoImport)
        await store.save(imported)
        #expect(store.workouts.contains { $0.name == "Importée" })
        await store.delete(imported)
        #expect(!store.workouts.contains { $0.name == "Importée" })
    }

    @Test func recordedSessionsAppearInTheHistory() async {
        let store = makeStore()
        await store.load()
        let record = SessionRecord(workout: DemoWorkout.darkZone, startedAt: Date(), duration: 900)
        await store.record(record)
        #expect(store.sessions.count == 1)
        await store.delete(record)
        #expect(store.sessions.isEmpty)
    }

    @Test func subtitlesDescribeEachFormat() {
        #expect(RootView.subtitle(of: DemoWorkout.darkZone) == "Every 5:00 × 6 · 4 étapes")
        #expect(RootView.subtitle(of: DemoWorkout.amrap) == "AMRAP 12 min")
        #expect(RootView.subtitle(of: DemoWorkout.fran) == "For Time · cap 10 min")
    }

    @Test func historyRowsSummarizeTheResult() {
        let sets = [SetResult(setIndex: 0, completionTime: 190, interval: 300), SetResult(setIndex: 1, completionTime: nil, interval: 300)]
        let every = SessionRecord(workout: DemoWorkout.darkZone, startedAt: Date(), duration: 600, setResults: sets)
        #expect(SessionDetailView.resultText(for: every) == "1/6 sets")
        let plain = SessionRecord(workout: DemoWorkout.fran, startedAt: Date(), duration: 754)
        #expect(SessionDetailView.resultText(for: plain) == "12:34")
    }

    @Test func homeStatsSummarizeSessionsAndWorkouts() {
        let old = SessionRecord(workout: DemoWorkout.fran, startedAt: Date(timeIntervalSince1970: 100), duration: 3_600)
        let recent = SessionRecord(workout: DemoWorkout.darkZone, startedAt: Date(timeIntervalSince1970: 500), duration: 12_000)
        let stats = HomeStats(sessions: [old, recent], workouts: DemoWorkout.all)
        #expect(stats.sessionCount == 2)
        #expect(stats.totalText == "4h20")          // 15 600 s
        #expect(stats.workoutCount == DemoWorkout.all.count)
        #expect(stats.lastSession?.id == recent.id)
    }

    @Test func homeStatsHandleAnEmptyHistory() {
        let stats = HomeStats(sessions: [], workouts: [])
        #expect(stats.lastSession == nil)
        #expect(stats.totalText == "0 s")
        let short = HomeStats(sessions: [SessionRecord(workout: DemoWorkout.fran, startedAt: Date(), duration: 2_520)], workouts: [])
        #expect(short.totalText == "42 min")
        // Une séance de moins d'une minute ne doit pas s'afficher « 0 min »
        let tiny = HomeStats(sessions: [SessionRecord(workout: DemoWorkout.fran, startedAt: Date(), duration: 35)], workouts: [])
        #expect(tiny.totalText == "35 s")
    }

    @Test func greetingFollowsTheHour() {
        #expect(HomeStats.greeting(hour: 8) == "GOOD MORNING")
        #expect(HomeStats.greeting(hour: 14) == "GOOD AFTERNOON")
        #expect(HomeStats.greeting(hour: 21) == "GOOD EVENING")
        #expect(HomeStats.greeting(hour: 2) == "GOOD EVENING")
    }

    @Test func greetingIncludesTheFirstNameWhenKnown() {
        #expect(HomeStats.greeting(hour: 14, name: "Dams") == "GOOD AFTERNOON, DAMS")
        #expect(HomeStats.greeting(hour: 8, name: "  ") == "GOOD MORNING")
    }

    @Test func profileKeepsTheFirstNameBetweenLaunches() {
        let defaults = UserDefaults(suiteName: "tests-\(UUID().uuidString)")!
        let first = ProfileStore(defaults: defaults)
        #expect(first.firstName.isEmpty)
        #expect(first.hasBeenAsked == false)
        first.setFirstName("  Damien ")
        let second = ProfileStore(defaults: defaults)
        #expect(second.firstName == "Damien")
        #expect(second.hasBeenAsked)
    }

    @Test func runnerRecordsStartEmptyAndSurviveRelaunch() {
        let defaults = UserDefaults(suiteName: "tests-\(UUID().uuidString)")!
        let first = ProfileStore(defaults: defaults)
        #expect(first.runner == RunnerProfile())
        #expect(first.runningRecordsSummary == "VMA · 5k · 10k · 15k")
        first.setRunner(RunnerProfile(fiveKSeconds: 23 * 60, fifteenKSeconds: 85 * 60))
        let second = ProfileStore(defaults: defaults)
        #expect(second.runner.fiveKSeconds == 1380)
        #expect(second.runner.fifteenKSeconds == 5100)
        #expect(second.runningRecordsSummary.contains("5k 23:00"))
        #expect(second.runningRecordsSummary.contains("15k 1:25:00"))
        #expect(second.runningRecordsSummary.hasPrefix("VMA 14.2 km/h")) // estimée depuis le 5 km
    }

    @Test func recordFieldsBecomeARunnerProfile() {
        let runner = RunningRecordsView.makeRunner(vma: "15,2", five: "23:00", ten: "", fifteen: "abc")
        #expect(runner.vmaKmh == 15.2)
        #expect(runner.vma == 15.2) // la saisie directe l'emporte
        #expect(runner.fiveKSeconds == 1380)
        #expect(runner.tenKSeconds == nil)
        #expect(runner.fifteenKSeconds == nil) // saisie invalide : ignorée
        #expect(RunningRecordsView.parseSpeed("0") == nil)
    }

    @Test func profileScreenTexts() {
        #expect(ProfileView.initial(for: "damien") == "D")
        #expect(ProfileView.initial(for: "  ") == "A")
        #expect(ProfileView.totalTimeText(seconds: 4 * 3600 + 20 * 60) == "4h20")
        #expect(ProfileView.totalTimeText(seconds: 45 * 60) == "45 min")
        #expect(ProfileView.totalTimeText(seconds: 0) == "0 min")
        #expect(ProfileView.favoriteFormat(in: []) == nil)
    }

    @Test func skippingTheQuestionIsRemembered() {
        let defaults = UserDefaults(suiteName: "tests-\(UUID().uuidString)")!
        let profile = ProfileStore(defaults: defaults)
        profile.markAsked()
        #expect(ProfileStore(defaults: defaults).hasBeenAsked)
        #expect(ProfileStore(defaults: defaults).firstName.isEmpty)
    }

    @Test func activityRowsDescribeEachFormatAndSessionCount() {
        #expect(ActivitiesView.meta(for: DemoWorkout.darkZone, sessionCount: 3) == "4 blocs · 6 rounds · 3 sessions")
        #expect(ActivitiesView.meta(for: DemoWorkout.amrap, sessionCount: 1) == "3 blocs · 12'00 cap · 1 session")
        #expect(ActivitiesView.meta(for: DemoWorkout.fran, sessionCount: 0).hasSuffix("no session yet"))
        let composite = Workout(name: "C", format: .amrap, steps: DemoWorkout.amrap.steps, capTime: 900, followingParts: [.rest(seconds: 180)])
        #expect(ActivitiesView.meta(for: composite, sessionCount: 0).hasPrefix("2 parties · 15'00 cap"))
    }

    @Test func aRedoRequestKeepsThePastValuesAndIsMarkedAsRedo() {
        var past = DemoWorkout.darkZone
        past.steps[0].value = 15            // valeurs de la session passée
        let record = SessionRecord(workout: past, startedAt: Date(), duration: 900)
        let request = RunRequest(workout: record.workout, isRedo: true)
        #expect(request.isRedo)
        #expect(request.workout.steps[0].value == 15)
        #expect(request.workout.id == DemoWorkout.darkZone.id)
        #expect(RunRequest(workout: past, isRedo: false).isRedo == false)
    }

    @Test func anActivityDoneOnceOpensItsResultOtherwiseItsSheet() {
        let first = SessionRecord(workout: DemoWorkout.darkZone, startedAt: Date(timeIntervalSince1970: 100), duration: 900)
        let second = SessionRecord(workout: DemoWorkout.darkZone, startedAt: Date(timeIntervalSince1970: 200), duration: 900)
        #expect(ActivitiesView.destination(forSessions: []) == .detail)
        #expect(ActivitiesView.destination(forSessions: [first]) == .session(first))
        #expect(ActivitiesView.destination(forSessions: [first, second]) == .detail)
    }
}
