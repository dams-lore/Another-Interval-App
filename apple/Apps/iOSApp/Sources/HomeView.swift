import SwiftUI
import Domain
import DesignSystem
import FeatureWorkoutRun

/// Chiffres et textes de la Home (purs, testés).
struct HomeStats: Equatable {
    let sessionCount: Int
    let totalSeconds: TimeInterval
    let workoutCount: Int
    let lastSession: SessionRecord?

    init(sessions: [SessionRecord], workouts: [Workout]) {
        sessionCount = sessions.count
        totalSeconds = sessions.reduce(0) { $0 + $1.duration }
        workoutCount = workouts.count
        lastSession = sessions.max { $0.startedAt < $1.startedAt }
    }

    /// « 4h20 » à partir d'une heure, « 42 min » en dessous, « 35 s » sous la minute.
    var totalText: String {
        let seconds = Int(totalSeconds)
        if seconds >= 3_600 { return String(format: "%dh%02d", seconds / 3_600, (seconds % 3_600) / 60) }
        if seconds >= 60 { return "\(seconds / 60) min" }
        return "\(seconds) s"
    }

    /// « GOOD MORNING, DAMS » (le prénom est facultatif).
    static func greeting(hour: Int, name: String = "") -> String {
        let base: String
        switch hour {
        case 5..<12: base = "GOOD MORNING"
        case 12..<18: base = "GOOD AFTERNOON"
        default: base = "GOOD EVENING"
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? base : "\(base), \(trimmed.uppercased())"
    }
}

/// Teinte « verre » associée à un format de séance (badges, tuiles).
func formatTint(_ format: WorkoutFormat) -> DS.Tint {
    switch format {
    case .forTime: .forTime
    case .amrap: .amrap
    case .intervals: .intervals
    case .emom: .emom
    }
}

/// Couleur associée à un format de séance (badges et cartes).
func formatColor(_ format: WorkoutFormat) -> Color {
    switch format {
    case .forTime: DS.Colors.accentPurple
    case .amrap: DS.Colors.accentGreen
    case .intervals: DS.Colors.accentBlue
    case .emom: DS.Colors.accentOrange
    }
}

/// Petit badge « For Time », « AMRAP »… dans la couleur du format.
struct FormatBadge: View {
    let workout: Workout

    var body: some View {
        FormatChip(workout.formatLabel, tint: formatTint(workout.format))
    }
}

/// Marge basse des écrans d'onglet : la barre flottante est posée par-dessus (68 + 22 + 16).
let tabBarInset: CGFloat = 110

/// Écran d'accueil (design Liquid Glass, artboard « Home »).
struct HomeView: View {
    let store: LibraryStore
    let profile: ProfileStore
    let onNewWorkout: () -> Void
    let onOpen: (Workout) -> Void
    let onSeeAll: () -> Void
    let onOpenSession: (SessionRecord) -> Void

    @State private var askName = false
    @State private var nameDraft = ""

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        let stats = HomeStats(sessions: store.sessions, workouts: store.workouts)
        ZStack {
            LiquidBackground(halos: Halo.home)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero(stats)
                    lastSession(stats)
                    workoutsSection
                }
                .padding(.horizontal, 22).padding(.top, 12)
            }
            .contentMargins(.bottom, tabBarInset, for: .scrollContent)
        }
        .alert("Ton prénom", isPresented: $askName) {
            TextField("Prénom", text: $nameDraft)
            Button("OK") { profile.setFirstName(nameDraft) }
            Button("Plus tard", role: .cancel) { profile.markAsked() }
        } message: {
            Text("Il s'affichera à côté de la salutation, sur l'accueil.")
        }
        .task {
            // Première ouverture : on demande le prénom une seule fois.
            if !profile.hasBeenAsked {
                nameDraft = profile.firstName
                askName = true
            }
        }
    }

    // MARK: - Hero

    private func hero(_ stats: HomeStats) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                nameDraft = profile.firstName
                askName = true
            } label: {
                Text(HomeStats.greeting(hour: Calendar.current.component(.hour, from: Date()), name: profile.firstName))
                    .font(.ds(10, .bold)).tracking(2.5).foregroundStyle(DS.Glass.muted)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 12)
            Text("Ready\nto work?")
                .font(.ds(48, .heavy)).tracking(-2.5).lineSpacing(-2)
                .foregroundStyle(DS.Glass.ink)
                .padding(.bottom, 24)
            quickStart
                .padding(.bottom, 12)
            statsPills(stats)
                .padding(.bottom, 20)
        }
    }

    private var quickStart: some View {
        Button(action: onNewWorkout) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("QUICK START")
                        .font(.ds(9, .bold)).tracking(2).foregroundStyle(Color.white.opacity(0.82))
                    Text("New Workout")
                        .font(.ds(22, .heavy)).tracking(-0.5).foregroundStyle(.white)
                    Text("From a photo")
                        .font(.ds(12)).foregroundStyle(Color.white.opacity(0.82))
                }
                Spacer()
                Image(systemName: "bolt")
                    .font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(LinearGradient(
                        colors: [Color.white.opacity(0.55), Color.white.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.7), lineWidth: 1))
            }
            .padding(20)
            .glassCTA(radius: 28)
        }
        .buttonStyle(.plain)
    }

    private func statsPills(_ stats: HomeStats) -> some View {
        HStack(spacing: 0) {
            pill("\(stats.sessionCount)", "sessions")
            Rectangle().fill(Color(hex: 0x2A1A24, opacity: 0.12)).frame(width: 1, height: 26)
            pill(stats.totalText, "total")
            Rectangle().fill(Color(hex: 0x2A1A24, opacity: 0.12)).frame(width: 1, height: 26)
            pill("\(stats.workoutCount)", "workouts")
        }
        .padding(.horizontal, 6).padding(.vertical, 13)
        .glassCard(radius: 26)
    }

    private func pill(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.ds(18, .heavy)).tracking(-0.5).foregroundStyle(DS.Glass.ink)
            Text(label.uppercased()).font(.ds(9, .semibold)).tracking(1).foregroundStyle(DS.Glass.muted)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Dernière séance

    private func lastSession(_ stats: HomeStats) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("LAST SESSION").font(.ds(10, .bold)).tracking(2).foregroundStyle(DS.Glass.muted)
            if let record = stats.lastSession {
                Button { onOpenSession(record) } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(record.workout.name)
                                .font(.ds(16, .bold)).foregroundStyle(DS.Glass.ink).lineLimit(1)
                            Text(record.startedAt.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                                .font(.ds(12)).foregroundStyle(DS.Glass.muted)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 6) {
                            Text(RunFormat.elapsed(record.duration))
                                .font(.ds(24, .heavy).monospacedDigit()).tracking(-1)
                                .foregroundStyle(DS.Glass.ink)
                            FormatBadge(workout: record.workout)
                        }
                    }
                    .padding(18)
                    .glassCard(radius: 28)
                }
                .buttonStyle(.plain)
            } else {
                Text("No session yet. Your first one will show up here.")
                    .font(.ds(14)).foregroundStyle(DS.Glass.muted)
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(radius: 28)
            }
        }
        .padding(.bottom, 20)
    }

    // MARK: - Séances

    private var workoutsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("WORKOUTS").font(.ds(10, .bold)).tracking(2).foregroundStyle(DS.Glass.muted)
                Spacer()
                Button(action: onSeeAll) {
                    Text("See all →").font(.ds(11, .bold)).foregroundStyle(DS.Glass.violet)
                }
            }
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(store.workouts.prefix(5)) { workout in
                    card(workout)
                }
                newCard
            }
        }
        .padding(.bottom, 20)
    }

    private func card(_ workout: Workout) -> some View {
        let tint = formatTint(workout.format)
        return Button { onOpen(workout) } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text(workout.name)
                    .font(.ds(13, .bold)).foregroundStyle(DS.Glass.ink)
                    .lineLimit(2).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                Spacer(minLength: 0)
                Text(workout.formatLabel).font(.ds(10, .bold)).foregroundStyle(tint.text)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
            .glassCard(radius: 22, tint: tint, blur: false)
        }
        .buttonStyle(.plain)
    }

    private var newCard: some View {
        Button(action: onNewWorkout) {
            VStack(spacing: 4) {
                Image(systemName: "plus").font(.system(size: 22, weight: .light)).foregroundStyle(DS.Glass.violet)
                Text("New").font(.ds(11, .semibold)).foregroundStyle(DS.Glass.muted)
            }
            .frame(maxWidth: .infinity, minHeight: 92)
            .glassCard(radius: 22, blur: false)
        }
        .buttonStyle(.plain)
    }
}
