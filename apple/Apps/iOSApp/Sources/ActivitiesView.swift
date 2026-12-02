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
            DS.Colors.backgroundGradient.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    search
                    if filtered.isEmpty {
                        Text(query.isEmpty ? "No workout yet. Tap “+ New” to import one from a photo." : "No workout matches your search.")
                            .font(.system(size: 14)).foregroundStyle(DS.Colors.textSecondary)
                            .padding(.top, 8)
                    }
                    VStack(spacing: 10) {
                        ForEach(filtered) { workout in
                            row(workout, sessionCount: counts[workout.id] ?? 0)
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 40)
            }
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
            Text("Activities")
                .font(.system(size: 34, weight: .heavy)).tracking(-1.5).foregroundStyle(DS.Colors.textPrimary)
            Spacer()
            Button(action: onNew) {
                Text("+ New")
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .background(DS.Colors.accentPurple.opacity(0.65), in: RoundedRectangle(cornerRadius: DS.Radius.chip))
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.chip).stroke(Color.white.opacity(0.4), lineWidth: 1))
            }
        }
    }

    private var search: some View {
        TextField("Search workouts…", text: $query)
            .font(.system(size: 14)).foregroundStyle(DS.Colors.textPrimary)
            .padding(.horizontal, 14).frame(height: 44)
            .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.5), lineWidth: 1))
    }

    private func row(_ workout: Workout, sessionCount: Int) -> some View {
        let color = formatColor(workout.format)
        return Button { onOpen(workout) } label: {
            HStack(spacing: 0) {
                Rectangle().fill(color).frame(width: 4)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(workout.name)
                            .font(.system(size: 15, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                            .lineLimit(2).multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        FormatBadge(workout: workout)
                    }
                    Text(Self.meta(for: workout, sessionCount: sessionCount))
                        .font(.system(size: 12)).foregroundStyle(DS.Colors.textTertiary)
                }
                .padding(14)
                Text("›").font(.system(size: 22)).foregroundStyle(DS.Colors.textFaint).padding(.trailing, 14)
            }
            .background(DS.Colors.glass)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.chip))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.chip).stroke(DS.Colors.glassBorder, lineWidth: 1))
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
