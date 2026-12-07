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
                .font(.ds(11, .bold)).tracking(1.6).foregroundStyle(DS.Glass.muted)
            Text("moy. — · max —")
                .font(.ds(20, .heavy)).tracking(-0.6).foregroundStyle(DS.Glass.ink.opacity(0.35))
            Text("Pas de capteur connecté pendant cette séance. Connecte une ceinture ou ta montre avant le départ pour voir ta courbe.")
                .font(.ds(13)).foregroundStyle(DS.Glass.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(radius: 28)
    }
}

/// Courbe de FC de la séance entière + temps par zone. Un set, un bloc ou un mouvement touché plus bas se met en évidence
/// (la moyenne, le max et les zones ne portent alors que sur les plages choisies).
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

    /// Mesures prises dans les plages mises en avant (toutes les mesures sans sélection).
    private var shown: [HRSample] {
        let ranges = ranges
        if ranges.isEmpty { return samples }
        return samples.filter { sample in ranges.contains { sample.t >= $0.lowerBound && sample.t <= $0.upperBound } }
    }

    private var stats: HeartRateStats? { HeartRateStats(samples: shown) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("FRÉQUENCE CARDIAQUE")
                    .font(.ds(11, .bold)).tracking(1.6).foregroundStyle(DS.Glass.muted)
                Spacer()
                Text(highlightLabel ?? selectedSet.map { "SET \($0 + 1)" } ?? "SÉANCE ENTIÈRE")
                    .font(.ds(12, .bold)).foregroundStyle(DS.Glass.violetDark)
            }
            .padding(.bottom, 2)
            if let stats {
                Text("moy. \(stats.average) bpm · max \(stats.maximum)")
                    .font(.ds(20, .heavy)).tracking(-0.6).foregroundStyle(DS.Glass.ink)
                    .padding(.bottom, 10)
            } else {
                Text("Pas de mesure sur cette sélection.")
                    .font(.ds(13)).foregroundStyle(DS.Glass.muted)
                    .padding(.bottom, 10)
            }
            chart
            Rectangle().fill(Color.white.opacity(0.7)).frame(height: 1).padding(.vertical, 12)
            zoneRows
        }
        .padding(16)
        .glassCard(radius: 28)
    }

    private var chart: some View {
        Chart {
            ForEach(Array(ranges.enumerated()), id: \.offset) { _, range in
                RectangleMark(xStart: .value("Début", range.lowerBound), xEnd: .value("Fin", range.upperBound))
                    .foregroundStyle(DS.Glass.violet.opacity(0.2))
            }
            ForEach(Array(samples.enumerated()), id: \.offset) { _, sample in
                AreaMark(x: .value("Temps", sample.t), y: .value("bpm", sample.bpm))
                    .foregroundStyle(LinearGradient(
                        colors: [DS.Glass.violet.opacity(0.35), DS.Glass.violet.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Temps", sample.t), y: .value("bpm", sample.bpm))
                    .foregroundStyle(DS.Glass.violetDark)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [3, 3])).foregroundStyle(DS.Glass.muted.opacity(0.35))
                AxisValueLabel().font(.ds(10, .semibold)).foregroundStyle(DS.Glass.muted)
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisValueLabel {
                    if let seconds = value.as(Double.self) { Text(TimeFormat.short(seconds)).font(.ds(10, .semibold)).foregroundStyle(DS.Glass.muted) }
                }
            }
        }
        .frame(height: 150)
    }

    private var zoneRows: some View {
        let seconds = HeartRateZones.seconds(in: shown)
        let total = max(1, seconds.values.reduce(0, +))
        return VStack(spacing: 8) {
            ForEach(HeartRateZone.allCases.reversed(), id: \.self) { zone in
                let value = seconds[zone] ?? 0
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 3).fill(Self.color(for: zone)).frame(width: 10, height: 10)
                    Text(zone.title).font(.ds(11, .bold)).foregroundStyle(DS.Glass.ink).frame(width: 46, alignment: .leading)
                    Text(zone.rangeText).font(.ds(10, .semibold)).foregroundStyle(DS.Glass.muted).frame(width: 66, alignment: .leading)
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(DS.Glass.ink.opacity(0.1))
                            Capsule().fill(Self.color(for: zone)).frame(width: proxy.size.width * min(1, value / total))
                        }
                    }
                    .frame(height: 7)
                    Text(TimeFormat.short(value)).font(.ds(11, .bold).monospacedDigit()).foregroundStyle(DS.Glass.ink)
                        .frame(width: 40, alignment: .trailing)
                }
            }
        }
    }

    static func color(for zone: HeartRateZone) -> Color {
        switch zone {
        case .zone5: DS.Glass.zone5
        case .zone4: DS.Glass.zone4
        case .zone3: DS.Glass.zone3
        case .zone2: DS.Glass.zone2
        case .zone1: DS.Glass.zone1
        }
    }
}
