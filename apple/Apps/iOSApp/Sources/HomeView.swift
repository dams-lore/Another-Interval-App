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
        let color = formatColor(workout.format)
        Text(workout.formatLabel)
            .font(.system(size: 10, weight: .bold)).foregroundStyle(color)
            .padding(.horizontal, 10).padding(.vertical, 3)
            .background(color.opacity(0.19), in: RoundedRectangle(cornerRadius: DS.Radius.xs))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.xs).stroke(color.opacity(0.31), lineWidth: 1))
    }
}

/// Écran d'accueil (Figma « Home », nœud 5:3). Polices : Manrope pas encore embarquée → police système.
struct HomeView: View {
    let store: LibraryStore
    let profile: ProfileStore
    let onNewWorkout: () -> Void
    let onOpen: (Workout) -> Void
    let onSeeAll: () -> Void
    let onOpenSession: (SessionRecord) -> Void

    @State private var askName = false
    @State private var nameDraft = ""

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        let stats = HomeStats(sessions: store.sessions, workouts: store.workouts)
        ZStack {
            DS.Colors.backgroundGradient.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero(stats)
                    Rectangle().fill(Color.white.opacity(0.3)).frame(height: 1)
                        .padding(.horizontal, 22).padding(.bottom, 22)
                    lastSession(stats)
                    workoutsSection
                }
                .padding(.top, 24)
            }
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
                    .font(.system(size: 10, weight: .semibold)).tracking(2.5)
                    .foregroundStyle(DS.Colors.textTertiary)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 14)
            Text("Ready\nto work?")
                .font(.system(size: 48, weight: .heavy)).tracking(-2.5).lineSpacing(-4)
                .foregroundStyle(DS.Colors.textPrimary)
                .padding(.bottom, 30)
            quickStart
                .padding(.bottom, 14)
            statsPills(stats)
        }
        .padding(.horizontal, 24).padding(.bottom, 28)
    }

    private var quickStart: some View {
        Button(action: onNewWorkout) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("QUICK START")
                        .font(.system(size: 9, weight: .bold)).tracking(1.5).foregroundStyle(DS.Colors.textSecondary)
                    Text("New Workout")
                        .font(.system(size: 22, weight: .heavy)).tracking(-0.5).foregroundStyle(DS.Colors.textPrimary)
                    Text("From a photo")
                        .font(.system(size: 11)).foregroundStyle(DS.Colors.textTertiary)
                }
                Spacer()
                Text("⚡")
                    .font(.system(size: 22))
                    .frame(width: 46, height: 46)
                    .background(DS.Colors.accentPurple.opacity(0.55), in: RoundedRectangle(cornerRadius: DS.Radius.small))
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.small).stroke(Color.white.opacity(0.5), lineWidth: 1))
            }
            .padding(20)
            .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.xl))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.xl).stroke(DS.Colors.glassBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func statsPills(_ stats: HomeStats) -> some View {
        HStack(spacing: 0) {
            pill("\(stats.sessionCount)", "DONE")
            Rectangle().fill(Color(red: 100 / 255, green: 60 / 255, blue: 80 / 255, opacity: 0.15)).frame(width: 1, height: 26)
            pill(stats.totalText, "TOTAL")
            Rectangle().fill(Color(red: 100 / 255, green: 60 / 255, blue: 80 / 255, opacity: 0.15)).frame(width: 1, height: 26)
            pill("\(stats.workoutCount)", "SAVED")
        }
        .padding(.horizontal, 6).padding(.vertical, 13)
        .background(DS.Colors.glassSoft, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.medium).stroke(Color.white.opacity(0.45), lineWidth: 1))
    }

    private func pill(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.system(size: 18, weight: .heavy)).tracking(-0.5).foregroundStyle(DS.Colors.textPrimary)
            Text(label).font(.system(size: 9)).tracking(1).foregroundStyle(DS.Colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Dernière séance

    private func lastSession(_ stats: HomeStats) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("LAST SESSION")
            if let record = stats.lastSession {
                Button { onOpenSession(record) } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(record.workout.name)
                                .font(.system(size: 16, weight: .bold)).foregroundStyle(DS.Colors.textPrimary).lineLimit(1)
                            Text(record.startedAt.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                                .font(.system(size: 12)).foregroundStyle(DS.Colors.textTertiary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 6) {
                            Text(RunFormat.elapsed(record.duration))
                                .font(.system(size: 22, weight: .heavy).monospacedDigit()).tracking(-1)
                                .foregroundStyle(DS.Colors.textPrimary)
                            FormatBadge(workout: record.workout)
                        }
                    }
                    .padding(18)
                    .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.large))
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.large).stroke(DS.Colors.glassBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            } else {
                Text("No session yet. Your first one will show up here.")
                    .font(.system(size: 14)).foregroundStyle(DS.Colors.textSecondary)
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.large))
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.large).stroke(DS.Colors.glassBorder, lineWidth: 1))
            }
        }
        .padding(.horizontal, 22).padding(.bottom, 22)
    }

    // MARK: - Séances

    private var workoutsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionLabel("WORKOUTS")
                Spacer()
                Button(action: onSeeAll) {
                    Text("See all →").font(.system(size: 11, weight: .bold)).foregroundStyle(DS.Colors.accentPurple)
                }
            }
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(store.workouts.prefix(5)) { workout in
                    card(workout)
                }
                newCard
            }
        }
        .padding(.horizontal, 22).padding(.bottom, 40)
    }

    private func card(_ workout: Workout) -> some View {
        let color = formatColor(workout.format)
        return Button { onOpen(workout) } label: {
            VStack(alignment: .leading, spacing: 12) {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 28, height: 4)
                Text(workout.name)
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                    .lineLimit(2).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
                HStack {
                    Text(workout.formatLabel).font(.system(size: 10, weight: .bold)).foregroundStyle(color)
                    Spacer()
                    Text(workout.isMultiPart ? "\(workout.parts.count) parties" : "\(workout.steps.count) blocs").font(.system(size: 10)).foregroundStyle(DS.Colors.textFaint)
                }
            }
            .padding(16)
            .background(color.opacity(0.07), in: RoundedRectangle(cornerRadius: DS.Radius.chip))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.chip).stroke(color.opacity(0.21), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var newCard: some View {
        Button(action: onNewWorkout) {
            VStack(spacing: 4) {
                Text("+").font(.system(size: 28, weight: .ultraLight)).foregroundStyle(DS.Colors.textFaint)
                Text("New").font(.system(size: 11, weight: .semibold)).foregroundStyle(DS.Colors.textTertiary)
            }
            .frame(maxWidth: .infinity, minHeight: 90)
            .background(DS.Colors.glassFaint, in: RoundedRectangle(cornerRadius: DS.Radius.chip))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.chip).stroke(Color.white.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text).font(.system(size: 10, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textTertiary)
    }
}
