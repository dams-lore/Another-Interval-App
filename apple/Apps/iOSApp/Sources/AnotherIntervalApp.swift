import SwiftUI
import DesignSystem
import Domain
import FeatureWorkoutRun
import FeaturePhotoImport
import Platform
import Backend
import DataLayer
import WearableGarmin

@main
struct AnotherIntervalApp: App {
    init() {
        CrashReporting.start()
    }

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
    /// Schéma d'URL par lequel Garmin Connect rouvre l'app : le bundle ID de la version en cours (déclaré dans Project.swift).
    static var garminURLScheme: String { urlScheme(forBundleIdentifier: Bundle.main.bundleIdentifier) }

    static func urlScheme(forBundleIdentifier bundleIdentifier: String?) -> String {
        bundleIdentifier ?? "app.anotherinterval.ios"
    }

    /// Identifiant de l'app de la montre (watch-garmin/manifest.xml) : le même pour toutes les versions de l'app iPhone.
    static let garminAppID = UUID(uuidString: "b7f361a8-07d8-46e0-8f4a-54ca7546e917")!

    static var telemetryAppID: String {
        (Bundle.main.object(forInfoDictionaryKey: "TelemetryDeckAppID") as? String) ?? ""
    }
}

/// Services branchés sur le serveur (import par photo, consentements). Sans configuration, ils renvoient une erreur claire.
struct AppServices {
    let importService: any WorkoutImportService
    let consentService: any ConsentService
    let analytics: any AnalyticsService
    /// Capteur de fréquence cardiaque, partagé par toutes les séances (la connexion reste active).
    let heartRate: any HeartRateSource
    /// Rameur Concept2 (moniteur PM5), partagé lui aussi.
    let erg: any ErgSource
    /// Montre Garmin (reçoit l'état de la séance Every X, renvoie les doubles taps).
    let wearable: GarminWearableLink

    @MainActor
    static func live() -> AppServices {
        let appID = AppConfig.telemetryAppID
        let wearable = GarminWearableLink(urlScheme: AppConfig.garminURLScheme, appUUID: AppConfig.garminAppID)
        let analytics: any AnalyticsService = appID.isEmpty ? NoAnalytics() : TelemetryDeckAnalytics(appID: appID)
        guard let config = AppConfig.supabase else {
            return AppServices(importService: UnavailableServices(), consentService: UnavailableServices(), analytics: analytics, heartRate: BluetoothHeartRateMonitor(), erg: BluetoothErgMonitor(), wearable: wearable)
        }
        let client = SupabaseClient(config: config, store: KeychainAuthSessionStore())
        return AppServices(
            importService: SupabaseWorkoutImportService(client: client),
            consentService: SupabaseConsentService(client: client),
            analytics: analytics,
            heartRate: BluetoothHeartRateMonitor(),
            erg: BluetoothErgMonitor(),
            wearable: wearable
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

/// Demande de lancement d'une séance ; `isRedo` : relance d'une session passée (n'écrase pas la séance enregistrée).
struct RunRequest: Identifiable {
    let id = UUID()
    let workout: Workout
    let isRedo: Bool
}

/// Écran d'accueil au lancement (« Splash 1 — Wordmark ») : beige uni, nom de l'app en violet.
struct SplashView: View {
    var body: some View {
        ZStack {
            DS.Glass.background.ignoresSafeArea()
            VStack(spacing: -6) {
                Text("Another")
                Text("Interval")
                Text("App")
            }
            .font(.ds(68, .heavy)).tracking(-3)
            .foregroundStyle(DS.Glass.violet)
            .multilineTextAlignment(.center)
        }
    }
}

/// Écran principal : Home et Activities (séances enregistrées + sessions faites).
struct RootView: View {
    private enum AppTab: Int, Hashable { case home, activities, profile }

    @State private var store: LibraryStore
    @State private var profile: ProfileStore
    @State private var tab: AppTab = .home
    @State private var running: RunRequest?
    @State private var detail: Workout?
    @State private var viewingSession: SessionRecord?
    @State private var showImport = false
    @State private var showSplash = true
    @State private var importModel: PhotoImportViewModel
    private let analytics: any AnalyticsService
    private let heartRate: any HeartRateSource
    private let erg: any ErgSource
    private let wearable: GarminWearableLink

    init(store: LibraryStore = .live(), profile: ProfileStore = ProfileStore(), services: AppServices = .live()) {
        analytics = services.analytics
        heartRate = services.heartRate
        erg = services.erg
        wearable = services.wearable
        _store = State(initialValue: store)
        _profile = State(initialValue: profile)
        _importModel = State(initialValue: PhotoImportViewModel(service: services.importService, consent: services.consentService))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .home:
                    HomeView(
                        store: store,
                        profile: profile,
                        onNewWorkout: openImport,
                        onOpen: start,
                        onSeeAll: { tab = .activities },
                        onOpenSession: { viewingSession = $0 }
                    )
                case .activities:
                    ActivitiesView(
                        store: store,
                        onNew: openImport,
                        onOpen: openActivity,
                        onRename: { workout, name in
                            var renamed = workout
                            renamed.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !renamed.name.isEmpty { Task { await store.save(renamed) } }
                        },
                        onDelete: { workout in Task { await store.delete(workout) } }
                    )
                case .profile:
                    ProfileView(profile: profile, sessions: store.sessions, workoutCount: store.workouts.count)
                }
            }
            FloatingTabBar(
                items: [
                    FloatingTabItem(id: AppTab.home.rawValue, title: "Home", systemImage: "house"),
                    FloatingTabItem(id: AppTab.activities.rawValue, title: "Activities", systemImage: "list.bullet"),
                    FloatingTabItem(id: AppTab.profile.rawValue, title: "Profile", systemImage: "person"),
                ],
                selection: Binding(get: { tab.rawValue }, set: { tab = AppTab(rawValue: $0) ?? .home })
            )
            .padding(.bottom, 4)
        }
        .tint(DS.Glass.violet)
        .preferredColorScheme(.light)
        .overlay {
            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .task {
                        try? await Task.sleep(for: .milliseconds(1_100))
                        withAnimation(.easeOut(duration: 0.3)) { showSplash = false }
                    }
            }
        }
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
        .onOpenURL { wearable.handleOpen(url: $0) }
        .fullScreenCover(item: $running) { request in
            RunHost(
                workout: request.workout,
                heartRate: heartRate,
                erg: erg,
                wearable: wearable,
                runner: profile.runner,
                onSessionFinished: { record in
                    Task { await store.record(record) }
                    analytics.track(.workoutFinished(
                        format: record.workout.format,
                        durationMinutes: Int(record.duration / 60),
                        completedSets: record.setResults.isEmpty ? nil : record.completedSets
                    ))
                },
                // Un « Redo » ne modifie pas la séance enregistrée : la session garde sa propre copie.
                onSave: { saved in
                    if !request.isRedo { Task { await store.save(saved) } }
                },
                onClose: { running = nil }
            )
        }
        .fullScreenCover(item: $detail) { workout in
            WorkoutDetailView(
                workout: workout,
                sessions: store.sessions.filter { $0.workout.id == workout.id },
                onStart: { started in
                    detail = nil
                    start(started)
                },
                onSave: { renamed in Task { await store.save(renamed) } },
                onDelete: {
                    detail = nil
                    Task { await store.delete(workout) }
                },
                onRedo: { record in
                    detail = nil
                    redo(record)
                },
                onClose: { detail = nil }
            )
        }
        .fullScreenCover(item: $viewingSession) { record in
            SessionDetailView(
                record: record,
                onRedo: {
                    viewingSession = nil
                    redo(record)
                },
                onClose: { viewingSession = nil }
            )
        }
    }

    /// Activité faite une seule fois : on va directement à son résultat ; sinon sa fiche (avec la liste des sessions s'il y en a plusieurs).
    private func openActivity(_ workout: Workout) {
        let sessions = store.sessions.filter { $0.workout.id == workout.id }
        switch ActivitiesView.destination(forSessions: sessions) {
        case .session(let record): viewingSession = record
        case .detail: detail = workout
        }
    }

    private func openImport() {
        importModel.reset()
        analytics.track(.photoImportOpened)
        showImport = true
    }

    private func start(_ workout: Workout) {
        analytics.track(.workoutStarted(format: workout.format, source: workout.source))
        running = RunRequest(workout: workout, isRedo: false)
    }

    /// Relance une session passée telle quelle : mêmes valeurs, nouvelle session enregistrée à part.
    private func redo(_ record: SessionRecord) {
        analytics.track(.workoutStarted(format: record.workout.format, source: record.workout.source))
        running = RunRequest(workout: record.workout, isRedo: true)
    }

    private func trackImport(_ workout: Workout) {
        if workout.source == .photoImport { analytics.track(.photoImportConfirmed(format: workout.format)) }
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
    @State private var setupModel: WorkoutSetupViewModel
    @State private var runModel: MultiPartRunViewModel?
    @State private var everyModel: EveryXViewModel
    private let isEveryX: Bool
    private let runner: RunnerProfile
    private let heartRate: any HeartRateSource
    private let erg: any ErgSource
    private let wearable: any WearableLink
    private let onSessionFinished: @MainActor (SessionRecord) -> Void
    private let onSave: @MainActor (Workout) -> Void
    let onClose: () -> Void

    init(
        workout: Workout,
        heartRate: any HeartRateSource,
        erg: any ErgSource,
        wearable: any WearableLink,
        runner: RunnerProfile = RunnerProfile(),
        onSessionFinished: @escaping @MainActor (SessionRecord) -> Void,
        onSave: @escaping @MainActor (Workout) -> Void,
        onClose: @escaping () -> Void
    ) {
        _setupModel = State(initialValue: WorkoutSetupViewModel(workout: workout))
        _everyModel = State(initialValue: EveryXViewModel(workout: workout, guidance: SystemGuidanceOutput(), onFinished: onSessionFinished, onSave: onSave, heartRate: heartRate, erg: erg, wearable: wearable))
        isEveryX = workout.format == .emom && !workout.steps.isEmpty && !workout.isMultiPart
        self.runner = runner
        self.heartRate = heartRate
        self.erg = erg
        self.wearable = wearable
        self.onSessionFinished = onSessionFinished
        self.onSave = onSave
        self.onClose = onClose
    }

    var body: some View {
        if isEveryX {
            EveryXView(model: everyModel, onClose: onClose)
        } else if let runModel {
            if let record = runModel.record {
                // Récap de fin pour toutes les séances (fin normale ou arrêt avec Stop).
                SessionSummaryView(record: record, onClose: onClose)
            } else {
                RunView(
                    viewModel: runModel.current,
                    partLabel: runModel.partLabel,
                    onStart: { runModel.start() },
                    onStop: { runModel.stopEarly() },
                    onClose: onClose
                )
                .id(runModel.partIndex)
            }
        } else {
            // Même écran avant départ pour tous les formats (comme les Every X).
            WorkoutSetupView(
                model: setupModel,
                heartRate: heartRate,
                erg: erg,
                wearable: wearable,
                onStart: { workout, countdown in
                    onSave(workout)
                    let model = MultiPartRunViewModel(
                        workout: workout, countdown: countdown, profile: runner,
                        guidance: SystemGuidanceOutput(), location: CoreLocationSource(), heartRate: heartRate, onFinished: onSessionFinished
                    )
                    runModel = model
                    model.start()
                },
                onSave: { onSave($0) },
                onClose: onClose
            )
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
