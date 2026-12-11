import SwiftUI
import Domain
import DesignSystem

/// Détail d'une séance : titre modifiable, fiche, lancer, sessions déjà faites, suppression.
struct WorkoutDetailView: View {
    let initialWorkout: Workout
    let sessions: [SessionRecord]
    let onStart: (Workout) -> Void
    let onSave: (Workout) -> Void
    let onDelete: () -> Void
    let onRedo: (SessionRecord) -> Void
    let onClose: () -> Void

    @State private var name: String
    @State private var confirmDelete = false
    @State private var isEditing = false
    /// Séance après correction à la main (remplace celle reçue tant que la fiche est ouverte).
    @State private var edited: Workout?
    @State private var openedSession: SessionRecord?
    /// Niveau choisi (RX, Inter +…) quand la séance en propose plusieurs.
    @State private var variantIndex: Int

    init(
        workout: Workout,
        sessions: [SessionRecord],
        onStart: @escaping (Workout) -> Void,
        onSave: @escaping (Workout) -> Void,
        onDelete: @escaping () -> Void,
        onRedo: @escaping (SessionRecord) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.initialWorkout = workout
        self.sessions = sessions
        self.onStart = onStart
        self.onSave = onSave
        self.onDelete = onDelete
        self.onRedo = onRedo
        self.onClose = onClose
        _name = State(initialValue: workout.name)
        _variantIndex = State(initialValue: workout.selectedVariant)
    }

    private var workout: Workout { edited ?? initialWorkout }

    /// La séance avec le niveau choisi appliqué.
    private var shown: Workout { workout.hasVariants ? workout.selectingVariant(at: variantIndex) : workout }

    var body: some View {
        ZStack {
            LiquidBackground(halos: Halo.detail)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        GlassIconButton("chevron.left", size: 40) { commitName(); onClose() }
                        Spacer()
                        Menu {
                            Button("Modifier la séance", systemImage: "pencil") { commitName(); isEditing = true }
                            Button("Supprimer cette séance", systemImage: "trash", role: .destructive) { confirmDelete = true }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 15, weight: .bold)).foregroundStyle(DS.Glass.ink)
                                .frame(width: 40, height: 40)
                                .glassCard(radius: 20, blur: false)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        FormatChip(shown.formatLabel, tint: formatTint(shown.format))
                        TitleField(text: $name, onCommit: commitName)
                        Text("Touche le titre pour le modifier")
                            .font(.ds(12)).foregroundStyle(DS.Glass.muted)
                    }
                    if workout.hasVariants { variantPicker }
                    ForEach(Array(shown.recapSections.enumerated()), id: \.offset) { _, section in
                        RecapCard(header: section.header, lines: section.lines, footnote: section.footnote)
                    }
                    sessionsSection
                }
                .padding(.horizontal, 22).padding(.top, 8)
            }
            .contentMargins(.bottom, 110, for: .scrollContent)
        }
        .overlay(alignment: .bottom) {
            Button {
                commitName()
                onStart(current)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill").font(.system(size: 14))
                    Text("Lancer la séance").font(.ds(17, .heavy))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: 58)
                .glassCTA(radius: 29)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 22).padding(.bottom, 8)
        }
        .confirmationDialog("Supprimer cette séance ?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { onDelete() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Ton historique de sessions reste conservé.")
        }
        .fullScreenCover(isPresented: $isEditing) {
            WorkoutEditView(
                workout: shown,
                onSave: { updated in
                    var saved = updated
                    saved.name = current.name
                    edited = saved
                    variantIndex = 0
                    onSave(saved)
                    isEditing = false
                },
                onClose: { isEditing = false }
            )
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

    /// Choix du niveau (RX, Inter +, Inter…) : la fiche et le lancement suivent le niveau choisi.
    private var variantPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow("Niveau")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(workout.variants.enumerated()), id: \.offset) { index, variant in
                        Button { variantIndex = index } label: {
                            Text(variant.label)
                                .font(.ds(14, .bold))
                                .foregroundStyle(index == variantIndex ? Color.white : DS.Glass.ink)
                                .padding(.horizontal, 16).frame(height: 40)
                                .background {
                                    if index == variantIndex { Color.clear.glassCTA(radius: 20) } else { Color.clear.glassCard(radius: 20, blur: false) }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var sessionsSection: some View {
        if !sessions.isEmpty {
            sessionsList
        }
    }

    private var sessionsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("History")
            VStack(spacing: 0) {
                ForEach(Array(sessions.enumerated()), id: \.element.id) { index, record in
                    Button { openedSession = record } label: {
                        HStack {
                            Text(record.startedAt.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute()))
                                .font(.ds(13, .semibold)).foregroundStyle(DS.Glass.ink)
                            Spacer()
                            Text(SessionDetailView.resultText(for: record))
                                .font(.ds(16, .heavy).monospacedDigit()).tracking(-0.5).foregroundStyle(DS.Glass.ink)
                        }
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if index < sessions.count - 1 { Rectangle().fill(DS.Glass.separator).frame(height: 1) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 2)
            .glassCard(radius: 24)
        }
    }

    /// La séance avec le titre actuellement saisi (un titre vide garde l'ancien).
    private var current: Workout {
        var updated = shown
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
