import SwiftUI
import DesignSystem
import Domain
import FeatureWorkoutRun
import FeaturePhotoImport
import Platform
import Backend
import DataLayer

@main
struct AnotherIntervalApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Adresse du serveur (Supabase) lue dans Info.plist ; remplie depuis Config/*.xcconfig.
enum AppConfig {
    static var supabase: SupabaseConfig? {
        let host = (Bundle.main.object(forInfoDictionaryKey: "SupabaseHost") as? String) ?? ""
        let key = (Bundle.main.object(forInfoDictionaryKey: "SupabasePublishableKey") as? String) ?? ""
        return SupabaseConfig(host: host, publishableKey: key)
    }
}

/// Identifiant public TelemetryDeck (Info.plist) ; vide = pas de statistiques.
extension AppConfig {
    static var telemetryAppID: String {
        (Bundle.main.object(forInfoDictionaryKey: "TelemetryDeckAppID") as? String) ?? ""
    }
}

/// Services branchés sur le serveur (import par photo, consentements). Sans configuration, ils renvoient une erreur claire.
struct AppServices {
    let importService: any WorkoutImportService
    let consentService: any ConsentService
    let analytics: any AnalyticsService

    static func live() -> AppServices {
        let appID = AppConfig.telemetryAppID
        let analytics: any AnalyticsService = appID.isEmpty ? NoAnalytics() : TelemetryDeckAnalytics(appID: appID)
        guard let config = AppConfig.supabase else {
            return AppServices(importService: UnavailableServices(), consentService: UnavailableServices(), analytics: analytics)
        }
        let client = SupabaseClient(config: config, store: KeychainAuthSessionStore())
        return AppServices(
            importService: SupabaseWorkoutImportService(client: client),
            consentService: SupabaseConsentService(client: client),
            analytics: analytics
        )
    }
}

struct UnavailableServices: WorkoutImportService, ConsentService {
    func importWorkout(imageData: Data, mimeType: String) async throws -> Workout {
        throw DomainError.validation("Le serveur n'est pas configuré.")
    }
    func hasConsent(_ type: ConsentType) async throws -> Bool {
        throw DomainError.validation("Le serveur n'est pas configuré.")
    }
    func grant(_ type: ConsentType) async throws {
        throw DomainError.validation("Le serveur n'est pas configuré.")
    }
}

/// Écran principal : mes séances (démo + importées + enregistrées) et l'historique.
struct RootView: View {
    private enum AppTab: Hashable { case home, activities, history }

    @State private var store: LibraryStore
    @State private var tab: AppTab = .home
    @State private var selected: Workout?
    @State private var showImport = false
    @State private var importModel: PhotoImportViewModel
    private let analytics: any AnalyticsService

    init(store: LibraryStore = .live(), services: AppServices = .live()) {
        analytics = services.analytics
        _store = State(initialValue: store)
        _importModel = State(initialValue: PhotoImportViewModel(service: services.importService, consent: services.consentService))
    }

    var body: some View {
        TabView(selection: $tab) {
            HomeView(
                store: store,
                onNewWorkout: openImport,
                onOpen: start,
                onSeeAll: { tab = .activities },
                onSeeHistory: { tab = .history }
            )
            .tabItem { Label("Home", systemImage: "house.fill") }
            .tag(AppTab.home)

            activitiesTab
                .tabItem { Label("Activities", systemImage: "figure.run") }
                .tag(AppTab.activities)

            HistoryView(store: store)
                .tabItem { Label("History", systemImage: "clock") }
                .tag(AppTab.history)
        }
        .tint(DS.Colors.accentPurple)
        .preferredColorScheme(.light)
        .task {
            await store.load()
            analytics.track(.appLaunched)
        }
        .sheet(isPresented: $showImport) {
            PhotoImportView(
                viewModel: importModel,
                onStart: { workout in
                    Task { await store.save(workout) }
                    trackImport(workout)
                    showImport = false
                    start(workout)
                },
                onSave: { workout in
                    Task { await store.save(workout) }
                    trackImport(workout)
                    showImport = false
                },
                onClose: { showImport = false }
            )
        }
        .fullScreenCover(item: $selected) { workout in
            RunHost(
                workout: workout,
                onSessionFinished: { record in
                    Task { await store.record(record) }
                    analytics.track(.workoutFinished(
                        format: record.workout.format,
                        durationMinutes: Int(record.duration / 60),
                        completedSets: record.setResults.isEmpty ? nil : record.completedSets
                    ))
                },
                onClose: { selected = nil }
            )
        }
    }

    private func openImport() {
        importModel.reset()
        analytics.track(.photoImportOpened)
        showImport = true
    }

    private func start(_ workout: Workout) {
        analytics.track(.workoutStarted(format: workout.format, source: workout.source))
        selected = workout
    }

    private func trackImport(_ workout: Workout) {
        if workout.source == .photoImport { analytics.track(.photoImportConfirmed(format: workout.format)) }
    }

    /// Liste complète des séances (démo, importées, enregistrées).
    private var activitiesTab: some View {
        NavigationStack {
            List {
                Section {
                    Button(action: openImport) {
                        Label("Importer une séance par photo", systemImage: "camera.viewfinder")
                            .font(.headline)
                    }
                    .listRowBackground(DS.Colors.glass)
                }
                Section("Mes séances") {
                    ForEach(store.workouts) { workout in
                        Button { start(workout) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(workout.name).font(.headline).foregroundStyle(.primary)
                                Text(Self.subtitle(of: workout)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .listRowBackground(DS.Colors.glass)
                    }
                    .onDelete { offsets in
                        let doomed = offsets.map { store.workouts[$0] }
                        Task { for workout in doomed { await store.delete(workout) } }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(DS.Colors.backgroundGradient.ignoresSafeArea())
            .navigationTitle("Activities")
        }
    }

    /// Une ligne de description : « Every 5:00 × 6 · 4 étapes », « AMRAP 12 min »…
    static func subtitle(of workout: Workout) -> String {
        switch workout.format {
        case .emom:
            let interval = RunFormat.short(workout.intervalSeconds ?? 60)
            return "Every \(interval) × \(workout.rounds ?? 1) · \(workout.steps.count) étapes"
        case .amrap:
            return "AMRAP \(Int((workout.capTime ?? 0) / 60)) min"
        case .forTime:
            return "For Time" + (workout.capTime.map { " · cap \(Int($0 / 60)) min" } ?? "")
        case .intervals:
            return "Fractionné · \(workout.rounds ?? 1) tours · \(workout.steps.count) blocs"
        }
    }
}

/// Garde le ViewModel de la séance en vie pendant toute la présentation.
/// Les séances « Every X × N » (EMOM) ouvrent leur parcours dédié, les autres l'écran de séance classique.
struct RunHost: View {
    @State private var runModel: RunViewModel
    @State private var everyModel: EveryXViewModel
    private let isEveryX: Bool
    let onClose: () -> Void

    init(workout: Workout, onSessionFinished: @escaping @MainActor (SessionRecord) -> Void, onClose: @escaping () -> Void) {
        _runModel = State(initialValue: RunViewModel(workout: workout, guidance: SystemGuidanceOutput(), onFinished: onSessionFinished))
        _everyModel = State(initialValue: EveryXViewModel(workout: workout, guidance: SystemGuidanceOutput(), onFinished: onSessionFinished))
        isEveryX = workout.format == .emom && !workout.steps.isEmpty
        self.onClose = onClose
    }

    var body: some View {
        if isEveryX {
            EveryXView(model: everyModel, onClose: onClose)
        } else {
            RunView(viewModel: runModel, onClose: onClose)
        }
    }
}

enum DemoWorkout {
    static let breakfastClub = Workout(
        name: "Breakfast Club",
        format: .intervals,
        steps: [
            Step(type: .time, movement: "400m Run", value: 90),
            Step(type: .time, movement: "Rest", value: 30),
        ],
        rounds: 4
    )

    static let emom = Workout(
        name: "EMOM 10 — Burpees",
        format: .emom,
        steps: [Step(type: .reps, movement: "10 Burpees", value: 10)],
        rounds: 10
    )

    static let amrap = Workout(
        name: "Cindy (AMRAP 12)",
        format: .amrap,
        steps: [
            Step(type: .reps, movement: "5 Pull-ups", value: 5),
            Step(type: .reps, movement: "10 Push-ups", value: 10),
            Step(type: .reps, movement: "15 Air squats", value: 15),
        ],
        capTime: 720
    )

    static let fran = Workout(
        name: "Fran",
        format: .forTime,
        steps: [
            Step(type: .reps, movement: "21-15-9 Thrusters", value: 45),
            Step(type: .reps, movement: "21-15-9 Pull-ups", value: 45),
        ],
        capTime: 600
    )

    /// Séance réelle de Dams (« Every 5:00 x 6 sets ») : intervalles de 5 minutes, tâches à enchaîner dans chacun.
    static let darkZone = Workout(
        name: "EMF RX - DARK ZONE Burpees And Row",
        format: .emom,
        steps: [
            Step(type: .reps, movement: "Row", value: 20, unit: "cal", notes: "H/F : 20/16"),
            Step(type: .reps, movement: "Burpees Over Row", value: 15),
            Step(type: .reps, movement: "Row", value: 20, unit: "cal", notes: "H/F : 20/16"),
            Step(type: .reps, movement: "Burpees Over Row", value: 15),
        ],
        rounds: 6,
        intervalSeconds: 300
    )

    static let all: [Workout] = [darkZone, breakfastClub, emom, amrap, fran]
}
