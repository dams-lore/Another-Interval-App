import SwiftUI
import Domain
import DesignSystem

/// Écran avant départ, identique pour tous les formats : titre, valeurs réglables, récap par partie,
/// « Départ dans », puis Démarrer / Enregistrer sans lancer.
public struct WorkoutSetupView: View {
    let model: WorkoutSetupViewModel
    let heartRate: (any HeartRateSource)?
    let erg: (any ErgSource)?
    let wearable: (any WearableLink)?
    let onStart: (Workout, TimeInterval) -> Void
    let onSave: (Workout) -> Void
    let onClose: () -> Void

    public init(
        model: WorkoutSetupViewModel,
        heartRate: (any HeartRateSource)? = nil,
        erg: (any ErgSource)? = nil,
        wearable: (any WearableLink)? = nil,
        onStart: @escaping (Workout, TimeInterval) -> Void,
        onSave: @escaping (Workout) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.model = model
        self.heartRate = heartRate
        self.erg = erg
        self.wearable = wearable
        self.onStart = onStart
        self.onSave = onSave
        self.onClose = onClose
    }

    @State private var showHeartRatePicker = false
    @State private var showErgPicker = false

    public var body: some View {
        ZStack {
            DS.Colors.backgroundGradient.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        BackButton(action: onClose)
                        Spacer()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        TitleField(text: Binding(get: { model.workout.name }, set: { model.rename($0) }))
                        Text("Touche le titre pour le modifier")
                            .font(.system(size: 12)).foregroundStyle(DS.Colors.textTertiary)
                    }

                    if !model.rows.isEmpty {
                        card {
                            Text("MODIFIABLE AVANT LE DÉPART")
                                .font(.system(size: 12, weight: .bold)).tracking(2)
                                .foregroundStyle(DS.Colors.textSecondary)
                            ForEach(model.rows) { row in
                                adjustRow(row.title, value: row.value,
                                          minus: { model.adjust(row, by: -1) }, plus: { model.adjust(row, by: 1) })
                            }
                        }
                    }

                    ForEach(Array(model.sections.enumerated()), id: \.offset) { sectionIndex, section in
                        card {
                            Text(section.header)
                                .font(.system(size: 12, weight: .bold)).tracking(2)
                                .foregroundStyle(DS.Colors.textSecondary)
                            ForEach(Array(section.lines.enumerated()), id: \.offset) { index, line in
                                HStack(alignment: .top, spacing: 10) {
                                    Text("\(index + 1)")
                                        .font(.system(size: 15, weight: .bold)).foregroundStyle(DS.Colors.textSecondary)
                                        .frame(width: 18, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(line)
                                            .font(.system(size: 22, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                                            .lineLimit(2).minimumScaleFactor(0.7)
                                        if let note = model.note(part: sectionIndex, step: index) {
                                            Text(note).font(.system(size: 13)).foregroundStyle(DS.Colors.textSecondary)
                                        }
                                    }
                                }
                            }
                            if let footnote = section.footnote {
                                Text(footnote).font(.system(size: 14)).foregroundStyle(DS.Colors.textSecondary)
                            }
                        }
                    }

                    if heartRate != nil || erg != nil || wearable != nil {
                        card {
                            if let source = heartRate {
                                DeviceRow(title: "♥  Fréquence cardiaque", source: source, detail: source.bpm.map(String.init)) {
                                    showHeartRatePicker = true
                                }
                            }
                            if let watch = wearable {
                                Button { watch.selectDevice() } label: {
                                    HStack {
                                        Text("⌚  Montre Garmin")
                                            .font(.system(size: 18, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                                        Spacer()
                                        Text(watch.statusText)
                                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(DS.Colors.accentPurple)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                            if let source = erg {
                                DeviceRow(title: "Rameur Concept2", source: source, detail: source.reading?.calories.map { "\($0) cal" }) {
                                    showErgPicker = true
                                }
                            }
                        }
                    }

                    card {
                        HStack {
                            Text("Départ dans")
                                .font(.system(size: 20, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                                .lineLimit(1).fixedSize()
                            Spacer(minLength: 12)
                            HStack(spacing: 4) {
                                ForEach([5.0, 10.0], id: \.self) { seconds in
                                    Button { model.countdown = seconds } label: {
                                        Text("\(Int(seconds)) s")
                                            .font(.system(size: 18, weight: .bold)).lineLimit(1).fixedSize()
                                            .foregroundStyle(model.countdown == seconds ? Color.white : DS.Colors.textSecondary)
                                            .padding(.horizontal, 18).padding(.vertical, 10)
                                            .background(model.countdown == seconds ? DS.Colors.textPrimary : Color.clear,
                                                        in: RoundedRectangle(cornerRadius: 16))
                                    }
                                }
                            }
                            .padding(4)
                            .background(Color.white.opacity(0.4), in: RoundedRectangle(cornerRadius: 20))
                        }
                    }

                    Button {
                        if let ready = model.readyWorkout { onStart(ready, model.countdown) }
                    } label: {
                        Text("Démarrer")
                            .font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 64)
                            .background(DS.Colors.accentGreen, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
                    }
                    Button {
                        if let ready = model.readyWorkout { onSave(ready) }
                        onClose()
                    } label: {
                        Text("Enregistrer sans lancer")
                            .font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.textPrimary)
                            .frame(maxWidth: .infinity).frame(height: 48)
                            .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
                    }
                }
                .padding(20)
            }
        }
        .sheet(isPresented: $showHeartRatePicker) {
            if let source = heartRate {
                DevicePickerView(
                    title: "Fréquence cardiaque",
                    help: "Active « Diffuser la FC » sur ta montre (ou mets ton capteur de poitrine), puis choisis-la dans la liste. Le Bluetooth ne marche pas dans le simulateur.",
                    source: source,
                    connectedDetail: { source.bpm.map { "\($0) bpm" } },
                    onClose: { showHeartRatePicker = false }
                )
            }
        }
        .sheet(isPresented: $showErgPicker) {
            if let source = erg {
                DevicePickerView(
                    title: "Rameur Concept2",
                    help: "1. Sur le moniteur PM5 : Menu → Connexion → Recherche… (ferme ErgData). 2. Ton moniteur apparaît ici : touche-le. Le Bluetooth ne marche pas dans le simulateur.",
                    source: source,
                    connectedDetail: { source.reading?.calories.map { "\($0) cal" } },
                    extraAction: source.canReset ? (title: "Remettre le rameur à zéro", action: { source.resetMachine() }) : nil,
                    onClose: { showErgPicker = false }
                )
            }
        }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) { content() }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 28))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(DS.Colors.glassBorder, lineWidth: 1))
    }

    private func adjustRow(_ title: String, value: String, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 20, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                .lineLimit(1).minimumScaleFactor(0.7)
            Spacer()
            roundButton("−", action: minus)
            Text(value)
                .font(.system(size: 22, weight: .heavy).monospacedDigit()).foregroundStyle(DS.Colors.textPrimary)
                .frame(minWidth: 60)
            roundButton("+", action: plus)
        }
    }

    private func roundButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(symbol)
                .font(.system(size: 22, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                .frame(width: 40, height: 40)
                .background(Color.white.opacity(0.5), in: Circle())
        }
    }
}
