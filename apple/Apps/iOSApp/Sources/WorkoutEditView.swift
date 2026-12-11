import SwiftUI
import Domain
import DesignSystem

/// Correction à la main d'une séance importée : exercices, valeurs, rounds, time cap.
struct WorkoutEditView: View {
    let workout: Workout
    let onSave: (Workout) -> Void
    let onClose: () -> Void

    @State private var parts: [WorkoutPart]
    @State private var errorMessage: String?

    init(workout: Workout, onSave: @escaping (Workout) -> Void, onClose: @escaping () -> Void) {
        self.workout = workout
        self.onSave = onSave
        self.onClose = onClose
        _parts = State(initialValue: workout.parts)
    }

    var body: some View {
        ZStack {
            LiquidBackground(halos: Halo.detail)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        GlassIconButton("xmark", size: 40) { onClose() }
                        Spacer()
                        Button(action: save) {
                            Text("Enregistrer")
                                .font(.ds(15, .heavy)).foregroundStyle(.white)
                                .padding(.horizontal, 20).frame(height: 40)
                                .glassCTA(radius: 20)
                        }
                        .buttonStyle(.plain)
                    }
                    ScreenTitle("Modifier la séance")
                    ForEach(Array(parts.indices), id: \.self) { index in
                        partCard(index)
                    }
                }
                .padding(.horizontal, 22).padding(.top, 8)
            }
            .contentMargins(.bottom, 40, for: .scrollContent)
        }
        .alert("Séance invalide", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func partCard(_ index: Int) -> some View {
        let part = parts[index]
        return VStack(alignment: .leading, spacing: 12) {
            Eyebrow(parts.count > 1 ? "Partie \(index + 1) · \(part.title ?? "")" : "Exercices")
            if let cap = part.capTime, part.format == .forTime || part.format == .amrap {
                Stepper(value: Binding(get: { Int(cap / 60) }, set: { parts[index].capTime = TimeInterval(max(1, $0) * 60) }), in: 1...120) {
                    Text("Time cap : \(Int(cap / 60)) min").font(.ds(14, .semibold)).foregroundStyle(DS.Glass.ink)
                }
            }
            if let rounds = part.rounds, part.format == .intervals || part.format == .emom {
                Stepper(value: Binding(get: { rounds }, set: { parts[index].rounds = max(1, $0) }), in: 1...100) {
                    Text("\(part.format == .emom ? "Sets" : "Tours") : \(rounds)").font(.ds(14, .semibold)).foregroundStyle(DS.Glass.ink)
                }
            }
            if let groupRounds = part.steps.compactMap(\.repeatCount).first(where: { $0 > 1 }) {
                Stepper(value: Binding(get: { groupRounds }, set: { setGroupRounds($0, in: index) }), in: 2...100) {
                    Text("Rounds du groupe : \(groupRounds)").font(.ds(14, .semibold)).foregroundStyle(DS.Glass.ink)
                }
            }
            ForEach($parts[index].steps) { $step in
                HStack(spacing: 8) {
                    TextField("Exercice", text: $step.movement)
                        .font(.ds(15, .semibold)).foregroundStyle(DS.Glass.ink)
                    TextField("0", value: $step.value, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .font(.ds(15, .bold).monospacedDigit()).foregroundStyle(DS.Glass.ink)
                        .frame(width: 64)
                    Text(step.unit ?? (step.type == .reps ? "reps" : ""))
                        .font(.ds(12)).foregroundStyle(DS.Glass.muted).frame(width: 34, alignment: .leading)
                    Button { remove(step.id, in: index) } label: {
                        Image(systemName: "trash").font(.system(size: 14)).foregroundStyle(DS.Glass.muted)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Supprimer cet exercice")
                }
                .padding(.vertical, 4)
            }
            Button {
                parts[index].steps.append(Step(type: .reps, movement: "Exercice", value: 10))
            } label: {
                Label("Ajouter un exercice", systemImage: "plus")
                    .font(.ds(14, .bold)).foregroundStyle(DS.Glass.violetDark)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 24)
    }

    private func setGroupRounds(_ value: Int, in part: Int) {
        for step in parts[part].steps.indices where (parts[part].steps[step].repeatCount ?? 1) > 1 {
            parts[part].steps[step].repeatCount = value
        }
    }

    private func remove(_ id: UUID, in part: Int) {
        parts[part].steps.removeAll { $0.id == id }
    }

    private func save() {
        let cleaned = parts.map { part -> WorkoutPart in
            var copy = part
            copy.steps = part.steps.map { step in
                var s = step
                s.movement = step.movement.trimmingCharacters(in: .whitespacesAndNewlines)
                return s
            }
            return copy
        }
        let updated = workout.replacingParts(cleaned)
        do {
            try updated.validate()
            onSave(updated)
        } catch {
            if case .validation(let message)? = error as? DomainError { errorMessage = message } else { errorMessage = error.localizedDescription }
        }
    }
}
