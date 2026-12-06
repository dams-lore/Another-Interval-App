import SwiftUI
import Domain
import DesignSystem

/// Récap de fin pour toutes les séances (hors Every X, qui garde son récap set par set) :
/// temps total, courbe de fréquence cardiaque, puis « bloc par bloc » (toucher un bloc met sa FC en avant sur la courbe).
public struct SessionSummaryView: View {
    let record: SessionRecord
    let onRedo: (() -> Void)?
    let onClose: () -> Void

    @State private var selectedBlock: UUID?
    @State private var selectedMovement: String?

    public init(record: SessionRecord, onRedo: (() -> Void)? = nil, onClose: @escaping () -> Void) {
        self.record = record
        self.onRedo = onRedo
        self.onClose = onClose
    }

    private var highlightLabel: String? {
        if let selectedMovement { return selectedMovement.uppercased() }
        return selected?.title.uppercased()
    }

    private var selected: BlockResult? { record.blockResults.first { $0.id == selectedBlock } }

    public var body: some View {
        ZStack {
            DS.Colors.backgroundGradient.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    BackButton(action: onClose)
                    Text("\(record.workout.name.uppercased()) TERMINÉE")
                        .font(.system(size: 15, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.accentPurple)
                    Text(record.startedAt.formatted(.dateTime.weekday(.wide).day().month().hour().minute()))
                        .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
                    Text(RunFormat.elapsed(record.duration))
                        .font(.system(size: 84, weight: .heavy).monospacedDigit()).tracking(-3).foregroundStyle(DS.Colors.textPrimary)
                    HStack(spacing: 10) {
                        statCard(RunFormat.elapsed(record.duration), "Temps total")
                        statCard(roundsValue, roundsTitle)
                        statCard(record.workout.formatLabel, "Format")
                    }
                    heartRateSection
                    if !record.blockResults.movementSummaries.isEmpty { movementCard }
                    if !record.blockResults.isEmpty { blockList }
                    ShareLink(item: Self.shareText(for: record)) {
                        Text("Copier le résultat")
                            .font(.system(size: 17, weight: .semibold)).foregroundStyle(DS.Colors.accentPurple)
                            .frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    if let onRedo {
                        Button(action: onRedo) {
                            Text("↻  Redo")
                                .font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 64)
                                .background(DS.Colors.accentGreen, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
                        }
                    }
                }
                .padding(20)
            }
        }
    }

    // MARK: - Valeurs

    private var roundsValue: String {
        record.blockResults.isEmpty ? "\(record.roundsCompleted)" : "\(record.blockResults.filter { !$0.isRest }.count)"
    }

    private var roundsTitle: String {
        record.blockResults.isEmpty ? "Tours" : "Blocs"
    }

    @ViewBuilder
    private var heartRateSection: some View {
        if record.hrSamples.count >= 2 {
            HeartRateCard(
                samples: record.hrSamples, interval: 60, selectedSet: nil,
                highlightRange: selected?.range, highlightLabel: highlightLabel,
                highlightRanges: selectedMovement.map { record.blockResults.ranges(forMovement: $0) } ?? []
            )
        } else {
            HeartRateEmptyCard()
        }
    }

    /// Totaux par mouvement (ex. Row, Wall Ball) : quantité prévue cumulée et temps quand il est mesurable.
    private var movementCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("PAR MOUVEMENT")
                .font(.system(size: 12, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textSecondary)
            ForEach(record.blockResults.movementSummaries) { total in
                Button {
                    selectedBlock = nil
                    selectedMovement = (selectedMovement == total.movement) ? nil : total.movement
                } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(total.movement)
                            .font(.system(size: 17, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                        Spacer()
                        Text("× \(total.occurrences)")
                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(DS.Colors.textSecondary)
                    }
                    Text(Self.totalParts(total).joined(separator: " · "))
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.textPrimary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(RoundedRectangle(cornerRadius: 14)
                    .stroke(DS.Colors.accentPurple, lineWidth: selectedMovement == total.movement ? 2 : 0))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(DS.Colors.glassBorder, lineWidth: 1))
    }

    static func totalParts(_ total: MovementSummary) -> [String] {
        var parts: [String] = []
        if let d = total.duration { parts.append(RunFormat.short(d)) }
        if let r = total.reps { parts.append("\(r) reps") }
        if let m = total.meters { parts.append("\(Int(m.rounded())) m") }
        if let c = total.calories { parts.append("\(c) cal") }
        return parts.isEmpty ? ["—"] : parts
    }

    private var blockList: some View {
        let longest = max(1, record.blockResults.map(\.duration).max() ?? 1)
        return VStack(alignment: .leading, spacing: 10) {
            Text("BLOC PAR BLOC")
                .font(.system(size: 12, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textSecondary)
            ForEach(record.blockResults) { block in
                Button {
                    selectedMovement = nil
                    selectedBlock = (selectedBlock == block.id) ? nil : block.id
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(block.title)
                                .font(.system(size: 16, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Spacer()
                            Text(RunFormat.elapsed(block.duration))
                                .font(.system(size: 16, weight: .semibold).monospacedDigit()).foregroundStyle(DS.Colors.textSecondary)
                        }
                        GeometryReader { proxy in
                            Capsule()
                                .fill(block.isRest ? Color.white.opacity(0.7) : DS.Colors.accentPurple)
                                .frame(width: max(6, proxy.size.width * block.duration / longest))
                        }
                        .frame(height: 6)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.45), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14)
                        .stroke(DS.Colors.accentPurple, lineWidth: selectedBlock == block.id ? 2 : 0))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(DS.Colors.glassBorder, lineWidth: 1))
    }

    private func statCard(_ value: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: 22, weight: .heavy).monospacedDigit()).foregroundStyle(DS.Colors.textPrimary)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.system(size: 13)).foregroundStyle(DS.Colors.textSecondary)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Texte à partager

    static func shareText(for record: SessionRecord) -> String {
        var lines = ["\(record.workout.name) — \(RunFormat.elapsed(record.duration))"]
        if record.blockResults.isEmpty, record.roundsCompleted > 0 { lines.append("\(record.roundsCompleted) tours") }
        for total in record.blockResults.movementSummaries {
            lines.append("▸ \(total.movement) × \(total.occurrences) : \(totalParts(total).joined(separator: " · "))")
        }
        for block in record.blockResults {
            lines.append("• \(block.title) : \(RunFormat.elapsed(block.duration))")
        }
        if let stats = HeartRateStats(samples: record.hrSamples) {
            lines.append("FC moy. \(stats.average) · max \(stats.maximum) bpm")
        }
        return lines.joined(separator: "\n")
    }
}
