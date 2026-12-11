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
            LiquidBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        GlassIconButton("chevron.left", size: 40, action: onClose)
                        Spacer()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        TitleField(text: Binding(get: { model.workout.name }, set: { model.rename($0) }))
                        Text("Touche le titre pour le modifier")
                            .font(.ds(12)).foregroundStyle(DS.Glass.muted)
                    }

                    if !model.rows.isEmpty {
                        card {
                            Text("MODIFIABLE AVANT LE DÉPART")
                                .font(.ds(12, .bold)).tracking(2)
                                .foregroundStyle(DS.Glass.muted)
                            ForEach(model.rows) { row in
                                adjustRow(row.title, value: row.value,
                                          minus: { model.adjust(row, by: -1) }, plus: { model.adjust(row, by: 1) })
                            }
                        }
                    }

                    ForEach(Array(model.sections.enumerated()), id: \.offset) { sectionIndex, section in
                        card {
                            Text(section.header)
                                .font(.ds(12, .bold)).tracking(2)
                                .foregroundStyle(DS.Glass.muted)
                            ForEach(Array(section.lines.enumerated()), id: \.offset) { index, line in
                                HStack(alignment: .top, spacing: 10) {
                                    Text("\(index + 1)")
                                        .font(.ds(15, .bold)).foregroundStyle(DS.Glass.muted)
                                        .frame(width: 18, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(line)
                                            .font(.ds(22, .bold)).foregroundStyle(DS.Glass.ink)
                                            .lineLimit(2).minimumScaleFactor(0.7)
                                        if let note = model.note(part: sectionIndex, step: index) {
                                            Text(note).font(.ds(13)).foregroundStyle(DS.Glass.muted)
                                        }
                                    }
                                }
                            }
                            if let footnote = section.footnote {
                                Text(footnote).font(.ds(14)).foregroundStyle(DS.Glass.muted)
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
                                        Text("⌚  Watch")
                                            .font(.ds(18, .bold)).foregroundStyle(DS.Glass.ink)
                                        Spacer()
                                        Text(watch.statusText)
                                            .font(.ds(15, .semibold)).foregroundStyle(DS.Glass.violetDark)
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
                                .font(.ds(20, .bold)).foregroundStyle(DS.Glass.ink)
                                .lineLimit(1).fixedSize()
                            Spacer(minLength: 12)
                            HStack(spacing: 4) {
                                ForEach([5.0, 10.0], id: \.self) { seconds in
                                    Button { model.countdown = seconds } label: {
                                        Text("\(Int(seconds)) s")
                                            .font(.ds(18, .bold)).lineLimit(1).fixedSize()
                                            .foregroundStyle(model.countdown == seconds ? Color.white : DS.Glass.muted)
                                            .padding(.horizontal, 18).padding(.vertical, 10)
                                            .background(model.countdown == seconds ? DS.Glass.violet : Color.clear,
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
                            .font(.ds(17, .heavy)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 58)
                            .glassCTA(radius: 29)
                    }
                    Button {
                        if let ready = model.readyWorkout { onSave(ready) }
                        onClose()
                    } label: {
                        Text("Enregistrer sans lancer")
                            .font(.ds(16, .semibold)).foregroundStyle(DS.Glass.ink)
                            .frame(maxWidth: .infinity).frame(height: 48)
                            .glassCard(radius: 24, blur: false)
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
            .glassCard(radius: 28)
    }

    private func adjustRow(_ title: String, value: String, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.ds(20, .bold)).foregroundStyle(DS.Glass.ink)
                .lineLimit(2).minimumScaleFactor(0.8)
            Spacer()
            roundButton("−", action: minus)
            Text(value)
                .font(.ds(22, .heavy).monospacedDigit()).foregroundStyle(DS.Glass.ink)
                .frame(minWidth: 60)
            roundButton("+", action: plus)
        }
    }

    private func roundButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(symbol)
                .font(.ds(22, .bold)).foregroundStyle(DS.Glass.ink)
                .frame(width: 40, height: 40)
                .glassCard(radius: 20, blur: false)
        }
    }
}
