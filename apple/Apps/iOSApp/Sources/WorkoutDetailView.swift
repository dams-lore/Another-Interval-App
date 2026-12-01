import SwiftUI
import Domain
import DesignSystem

/// Détail d'une séance : titre modifiable, fiche, lancer, sessions déjà faites, suppression.
struct WorkoutDetailView: View {
    let workout: Workout
    let sessions: [SessionRecord]
    let onStart: (Workout) -> Void
    let onSave: (Workout) -> Void
    let onDelete: () -> Void
    let onRedo: (SessionRecord) -> Void
    let onClose: () -> Void

    @State private var name: String
    @State private var confirmDelete = false
    @State private var openedSession: SessionRecord?

    init(
        workout: Workout,
        sessions: [SessionRecord],
        onStart: @escaping (Workout) -> Void,
        onSave: @escaping (Workout) -> Void,
        onDelete: @escaping () -> Void,
        onRedo: @escaping (SessionRecord) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.workout = workout
        self.sessions = sessions
        self.onStart = onStart
        self.onSave = onSave
        self.onDelete = onDelete
        self.onRedo = onRedo
        self.onClose = onClose
        _name = State(initialValue: workout.name)
    }

    var body: some View {
        ZStack {
            DS.Colors.backgroundGradient.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Button("Fermer") { commitName(); onClose() }
                            .font(.system(size: 15, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                        Spacer()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("Nom de la séance", text: $name, axis: .vertical)
                            .font(.system(size: 34, weight: .heavy)).tracking(-1)
                            .foregroundStyle(DS.Colors.textPrimary)
                            .submitLabel(.done)
                            .onSubmit(commitName)
                        Text("Touche le titre pour le modifier")
                            .font(.system(size: 12)).foregroundStyle(DS.Colors.textTertiary)
                    }
                    RecapCard(header: workout.recapHeader, lines: workout.recapLines, footnote: workout.recapFootnote)
                    Button {
                        commitName()
                        onStart(current)
                    } label: {
                        Text("Lancer la séance")
                            .font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 60)
                            .background(DS.Colors.accentGreen, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
                    }
                    sessionsSection
                    Button("Supprimer cette séance", role: .destructive) { confirmDelete = true }
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity).padding(.top, 8)
                }
                .padding(20)
            }
        }
        .confirmationDialog("Supprimer cette séance ?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { onDelete() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Ton historique de sessions reste conservé.")
        }
        .fullScreenCover(item: $openedSession) { record in
            SessionDetailView(
                record: record,
                onRedo: {
                    openedSession = nil
                    onRedo(record)
                },
                onClose: { openedSession = nil }
            )
        }
        .onDisappear(perform: commitName)
    }

    @ViewBuilder
    private var sessionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SESSIONS")
                .font(.system(size: 10, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textTertiary)
            if sessions.isEmpty {
                Text("Pas encore de session pour cette séance.")
                    .font(.system(size: 14)).foregroundStyle(DS.Colors.textSecondary)
            }
            ForEach(sessions) { record in
                Button { openedSession = record } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(record.startedAt.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute()))
                                .font(.system(size: 15, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                        }
                        Spacer()
                        Text(SessionDetailView.resultText(for: record))
                            .font(.system(size: 15, weight: .semibold).monospacedDigit()).foregroundStyle(DS.Colors.textSecondary)
                        Text("›").font(.system(size: 20)).foregroundStyle(DS.Colors.textFaint)
                    }
                    .padding(16)
                    .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.large))
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.large).stroke(DS.Colors.glassBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// La séance avec le titre actuellement saisi (un titre vide garde l'ancien).
    private var current: Workout {
        var updated = workout
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { updated.name = trimmed }
        return updated
    }

    private func commitName() {
        let updated = current
        guard updated.name != workout.name else { return }
        onSave(updated)
    }
}
