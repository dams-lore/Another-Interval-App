import SwiftUI
import Domain
import DesignSystem

/// Liste des séances (Figma « Activities », nœud 10:2) : recherche, couleur par format, nombre de sessions faites.
struct ActivitiesView: View {
    let store: LibraryStore
    let onNew: () -> Void
    let onOpen: (Workout) -> Void
    let onRename: (Workout, String) -> Void
    let onDelete: (Workout) -> Void

    @State private var query = ""
    @State private var renaming: Workout?
    @State private var renameDraft = ""
    @State private var deleting: Workout?

    private var filtered: [Workout] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? store.workouts : store.workouts.filter { $0.name.localizedCaseInsensitiveContains(text) }
    }

    var body: some View {
        let counts = Dictionary(grouping: store.sessions, by: { $0.workout.id }).mapValues(\.count)
        ZStack {
            LiquidBackground(halos: Halo.activities)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    search
                    if filtered.isEmpty {
                        Text(query.isEmpty ? "No workout yet. Tap “+ New” to import one from a photo." : "No workout matches your search.")
                            .font(.ds(14)).foregroundStyle(DS.Glass.muted)
                            .padding(.top, 8)
                    }
                    VStack(spacing: 9) {
                        ForEach(filtered) { workout in
                            row(workout, sessionCount: counts[workout.id] ?? 0)
                        }
                    }
                }
                .padding(.horizontal, 22).padding(.top, 12)
            }
            .contentMargins(.bottom, tabBarInset, for: .scrollContent)
        }
        .alert("Renommer", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Nom de la séance", text: $renameDraft)
            Button("OK") {
                if let target = renaming { onRename(target, renameDraft) }
                renaming = nil
            }
            Button("Annuler", role: .cancel) { renaming = nil }
        }
        .confirmationDialog(
            "Supprimer cette séance ?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible
        ) {
            Button("Supprimer", role: .destructive) {
                if let target = deleting { onDelete(target) }
                deleting = nil
            }
            Button("Annuler", role: .cancel) { deleting = nil }
        } message: {
            Text("Ton historique de sessions reste conservé.")
        }
    }

    private var header: some View {
        HStack {
            ScreenTitle("Activities")
            Spacer()
            Button(action: onNew) {
                Text("+ New")
                    .font(.ds(13, .heavy)).foregroundStyle(.white)
                    .padding(.horizontal, 16).frame(height: 38)
                    .glassCTA(radius: 19)
            }
            .buttonStyle(.plain)
        }
    }

    private var search: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 14, weight: .medium)).foregroundStyle(DS.Glass.muted)
            TextField("Search workouts…", text: $query)
                .font(.ds(14)).foregroundStyle(DS.Glass.ink)
        }
        .padding(.horizontal, 16).frame(height: 46)
        .glassCard(radius: 23)
    }

    private func row(_ workout: Workout, sessionCount: Int) -> some View {
        let tint = formatTint(workout.format)
        return Button { onOpen(workout) } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(workout.name)
                        .font(.ds(15, .bold)).foregroundStyle(DS.Glass.ink)
                        .lineLimit(2).multilineTextAlignment(.leading)
                    Text(Self.meta(for: workout, sessionCount: sessionCount))
                        .font(.ds(12)).foregroundStyle(DS.Glass.muted)
                }
                Spacer(minLength: 4)
                FormatBadge(workout: workout)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(DS.Glass.muted)
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .glassCard(radius: 24, tint: tint, blur: false)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Renommer", systemImage: "pencil") {
                renameDraft = workout.name
                renaming = workout
            }
            Button("Supprimer", systemImage: "trash", role: .destructive) { deleting = workout }
        }
    }

    /// Où mène un tap sur une activité : jamais faite ou faite plusieurs fois → sa fiche ; faite une seule fois → son résultat.
    enum Destination: Equatable {
        case detail
        case session(SessionRecord)
    }

    static func destination(forSessions sessions: [SessionRecord]) -> Destination {
        sessions.count == 1 ? .session(sessions[0]) : .detail
    }

    /// « 6 blocs · 8 rounds · 3 sessions » (Figma).
    static func meta(for workout: Workout, sessionCount: Int) -> String {
        var parts = [workout.isMultiPart ? "\(workout.parts.count) parties" : "\(workout.steps.count) blocs"]
        switch workout.format {
        case .emom, .intervals:
            if let rounds = workout.rounds { parts.append("\(rounds) rounds") }
        case .amrap:
            if let cap = workout.capTime { parts.append("\(Int(cap / 60))'00 cap") }
        case .forTime:
            break
        }
        switch sessionCount {
        case 0: parts.append("no session yet")
        case 1: parts.append("1 session")
        default: parts.append("\(sessionCount) sessions")
        }
        return parts.joined(separator: " · ")
    }
}
