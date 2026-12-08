import SwiftUI
import Charts
import Domain
import DesignSystem

/// Choix d'un appareil Bluetooth (capteur de FC, rameur Concept2…).
struct DevicePickerView: View {
    let title: String
    let help: String
    let source: any BluetoothSource
    /// Complément affiché quand l'appareil est connecté (ex. la FC reçue).
    let connectedDetail: () -> String?
    /// Action supplémentaire quand l'appareil est connecté (ex. « Remettre le rameur à zéro »).
    var extraAction: (title: String, action: () -> Void)?
    let onClose: () -> Void

    var body: some View {
        ZStack {
            DS.Colors.backgroundGradient.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                BackButton(action: onClose)
                Text(title)
                    .font(.system(size: 30, weight: .heavy)).foregroundStyle(DS.Colors.textPrimary)
                Text(statusText)
                    .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
                if source.state == .scanning || !source.devices.isEmpty {
                    ScrollView {
                        VStack(spacing: 10) {
                            ForEach(source.devices) { device in
                                Button {
                                    source.connect(device)
                                } label: {
                                    HStack {
                                        Text(device.name).font(.system(size: 18, weight: .semibold)).foregroundStyle(DS.Colors.textPrimary)
                                        Spacer()
                                        Text("Connecter").font(.system(size: 14, weight: .bold)).foregroundStyle(DS.Colors.accentPurple)
                                    }
                                    .padding(16)
                                    .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.large))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                if case .connected = source.state, let extraAction {
                    Button(extraAction.title, action: extraAction.action)
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.accentPurple)
                }
                if case .connected = source.state {
                    Button("Déconnecter") { source.disconnect() }
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.accentError)
                }
                Spacer()
                Text(help)
                    .font(.system(size: 13)).foregroundStyle(DS.Colors.textTertiary)
            }
            .padding(20)
        }
        .onAppear { source.startScanning() }
        .onDisappear { source.stopScanning() }
    }

    private var statusText: String {
        switch source.state {
        case .idle: "Recherche d'un capteur…"
        case .scanning: "Recherche en cours… " + (source.devices.isEmpty ? "aucun capteur trouvé pour l'instant." : "choisis le tien.")
        case .connecting: "Connexion…"
        case .connected(let name): "Connecté à \(name)" + (connectedDetail().map { " — \($0)" } ?? ".")
        case .bluetoothOff: "Le Bluetooth est désactivé. Active-le dans les Réglages de l'iPhone."
        case .unauthorized: "Autorise le Bluetooth pour Another Interval : Réglages → Another Interval → Bluetooth."
        case .failed(let message): message
        }
    }
}

/// Ligne d'un appareil Bluetooth sur l'écran de départ (« ♥ Fréquence cardiaque », « Rameur Concept2 »).
struct DeviceRow: View {
    let title: String
    let source: any BluetoothSource
    let detail: String?
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                Text(title)
                    .font(.system(size: 18, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                Spacer()
                Text(summary)
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(DS.Colors.accentPurple)
            }
        }
        .buttonStyle(.plain)
    }

    private var summary: String {
        if case .connected(let name) = source.state { return detail.map { "\(name) · \($0)" } ?? name }
        return "Connecter"
    }
}

/// Emplacement de la FC quand aucun capteur n'était connecté : la place reste réservée.
struct HeartRateEmptyCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("FRÉQUENCE CARDIAQUE")
                .font(.system(size: 14, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textSecondary)
            Text("moy. — · max —")
                .font(.system(size: 22, weight: .heavy)).foregroundStyle(DS.Colors.textPrimary.opacity(0.35))
            Text("Pas de capteur connecté pendant cette séance. Connecte une ceinture ou ta montre avant le départ pour voir ta courbe.")
                .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(DS.Colors.glassBorder, lineWidth: 1))
    }
}

/// Courbe de FC de la séance entière ; un set touché dans la liste « Set par set » se met en évidence.
struct HeartRateCard: View {
    let samples: [HRSample]
    let interval: TimeInterval
    /// Set sélectionné (index) ou `nil` pour toute la séance.
    let selectedSet: Int?
    /// Plage de temps mise en avant (un bloc touché dans « Bloc par bloc ») : prioritaire sur `selectedSet`.
    var highlightRange: ClosedRange<TimeInterval>?
    var highlightLabel: String?
    /// Plusieurs plages mises en avant (un mouvement touché dans « Par mouvement ») : prioritaires sur les autres.
    var highlightRanges: [ClosedRange<TimeInterval>] = []

    private var ranges: [ClosedRange<TimeInterval>] {
        if !highlightRanges.isEmpty { return highlightRanges }
        if let highlightRange { return [highlightRange] }
        guard let selectedSet else { return [] }
        return [(Double(selectedSet) * interval)...(Double(selectedSet + 1) * interval)]
    }

    private var stats: HeartRateStats? {
        let ranges = ranges
        if ranges.isEmpty { return HeartRateStats(samples: samples) }
        return HeartRateStats(samples: samples.filter { sample in ranges.contains { sample.t >= $0.lowerBound && sample.t <= $0.upperBound } })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("FRÉQUENCE CARDIAQUE")
                    .font(.system(size: 14, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textSecondary)
                Spacer()
                Text(highlightLabel ?? selectedSet.map { "SET \($0 + 1)" } ?? "SÉANCE ENTIÈRE")
                    .font(.system(size: 12, weight: .bold)).foregroundStyle(DS.Colors.accentPurple)
            }
            if let stats {
                Text("moy. \(stats.average) bpm · max \(stats.maximum)")
                    .font(.system(size: 22, weight: .heavy)).foregroundStyle(DS.Colors.textPrimary)
            } else {
                Text("Pas de mesure sur ce bloc.")
                    .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
            }
            Chart {
                ForEach(Array(ranges.enumerated()), id: \.offset) { _, range in
                    RectangleMark(xStart: .value("Début", range.lowerBound), xEnd: .value("Fin", range.upperBound))
                        .foregroundStyle(DS.Colors.accentPurple.opacity(0.18))
                }
                ForEach(Array(samples.enumerated()), id: \.offset) { _, sample in
                    LineMark(x: .value("Temps", sample.t), y: .value("bpm", sample.bpm))
                        .foregroundStyle(DS.Colors.accentPurple)
                        .interpolationMethod(.catmullRom)
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { value in
                    AxisValueLabel {
                        if let seconds = value.as(Double.self) { Text(TimeFormat.short(seconds)).font(.system(size: 10)) }
                    }
                }
            }
            .frame(height: 150)
        }
        .padding(18)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(DS.Colors.glassBorder, lineWidth: 1))
    }
}
