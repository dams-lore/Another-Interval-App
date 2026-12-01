import SwiftUI
import Charts
import Domain
import DesignSystem

/// Choix du capteur de fréquence cardiaque (liste des appareils Bluetooth qui diffusent leur FC).
struct HeartRatePickerView: View {
    let source: any HeartRateSource
    let onClose: () -> Void

    var body: some View {
        ZStack {
            DS.Colors.backgroundGradient.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                BackButton(action: onClose)
                Text("Fréquence cardiaque")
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
                if case .connected = source.state {
                    Button("Déconnecter") { source.disconnect() }
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.accentError)
                }
                Spacer()
                Text("Active « Diffuser la FC » sur ta montre (ou mets ton capteur de poitrine), puis choisis-la dans la liste. Le Bluetooth ne marche pas dans le simulateur.")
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
        case .connected(let name): "Connecté à \(name)" + (source.bpm.map { " — \($0) bpm" } ?? ".")
        case .bluetoothOff: "Le Bluetooth est désactivé. Active-le dans les Réglages de l'iPhone."
        case .unauthorized: "Autorise le Bluetooth pour Another Interval : Réglages → Another Interval → Bluetooth."
        case .failed(let message): message
        }
    }
}

/// Ligne « Fréquence cardiaque » de l'écran de départ.
struct HeartRateRow: View {
    let source: any HeartRateSource
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                Text("♥  Fréquence cardiaque")
                    .font(.system(size: 18, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                Spacer()
                Text(summary)
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(DS.Colors.accentPurple)
            }
        }
        .buttonStyle(.plain)
    }

    private var summary: String {
        if case .connected(let name) = source.state { return source.bpm.map { "\(name) · \($0)" } ?? name }
        return "Connecter"
    }
}

/// Courbe de FC de la séance entière ; un set touché dans la liste « Set par set » se met en évidence.
struct HeartRateCard: View {
    let samples: [HRSample]
    let interval: TimeInterval
    /// Set sélectionné (index) ou `nil` pour toute la séance.
    let selectedSet: Int?

    private var range: ClosedRange<TimeInterval>? {
        guard let selectedSet else { return nil }
        return (Double(selectedSet) * interval)...(Double(selectedSet + 1) * interval)
    }

    private var stats: HeartRateStats? {
        if let range { return HeartRateStats(samples: samples, from: range.lowerBound, to: range.upperBound) }
        return HeartRateStats(samples: samples)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("FRÉQUENCE CARDIAQUE")
                    .font(.system(size: 14, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textSecondary)
                Spacer()
                Text(selectedSet.map { "SET \($0 + 1)" } ?? "SÉANCE ENTIÈRE")
                    .font(.system(size: 12, weight: .bold)).foregroundStyle(DS.Colors.accentPurple)
            }
            if let stats {
                Text("moy. \(stats.average) bpm · max \(stats.maximum)")
                    .font(.system(size: 22, weight: .heavy)).foregroundStyle(DS.Colors.textPrimary)
            } else {
                Text("Pas de mesure sur ce set.")
                    .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
            }
            Chart {
                if let range {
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
