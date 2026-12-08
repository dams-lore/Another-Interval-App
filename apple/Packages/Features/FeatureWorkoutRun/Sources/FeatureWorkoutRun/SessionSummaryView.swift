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
            LiquidBackground(halos: Halo.summary)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    SummaryTopBar(onClose: onClose)
                        .padding(.bottom, 6)
                    Text("\(record.workout.name.uppercased()) TERMINÉE")
                        .font(.ds(11, .bold)).tracking(2).foregroundStyle(DS.Glass.violetDark)
                    Text(RunFormat.elapsed(record.duration))
                        .font(.ds(48, .heavy).monospacedDigit()).tracking(-2).foregroundStyle(DS.Glass.ink)
                    Text(record.startedAt.formatted(.dateTime.weekday(.wide).day().month().hour().minute()))
                        .font(.ds(13)).foregroundStyle(DS.Glass.muted)
                        .padding(.bottom, 4)
                    HStack(spacing: 8) {
                        SummaryStat(value: RunFormat.elapsed(record.duration), title: "Temps total")
                        SummaryStat(value: roundsValue, title: roundsTitle)
                        SummaryStat(value: record.workout.formatLabel, title: "Format")
                    }
                    heartRateSection
                    if !record.blockResults.movementSummaries.isEmpty { movementCard }
                    if !record.blockResults.isEmpty { blockList }
                    SummaryActions(shareText: Self.shareText(for: record), onRedo: onRedo)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 24)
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

    /// Totaux par mouvement (ex. Row, Wall Ball) : toucher une ligne met ses plages en avant sur la courbe de FC.
    private var movementCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SummaryCardTitle("PAR MOUVEMENT")
            ForEach(record.blockResults.movementSummaries) { total in
                Button {
                    selectedBlock = nil
                    selectedMovement = (selectedMovement == total.movement) ? nil : total.movement
                } label: {
                    SummaryTile(selected: selectedMovement == total.movement) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(total.movement)
                                    .font(.ds(15, .heavy)).foregroundStyle(DS.Glass.ink)
                                Spacer()
                                Text("× \(total.occurrences)")
                                    .font(.ds(13, .bold)).foregroundStyle(DS.Glass.muted)
                            }
                            Text(Self.totalParts(total).joined(separator: " · "))
                                .font(.ds(12.5, .semibold)).foregroundStyle(DS.Glass.muted)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 28)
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
        return VStack(alignment: .leading, spacing: 8) {
            SummaryCardTitle("BLOC PAR BLOC")
                .padding(.bottom, 2)
            ForEach(record.blockResults) { block in
                Button {
                    selectedMovement = nil
                    selectedBlock = (selectedBlock == block.id) ? nil : block.id
                } label: {
                    SummaryTile(selected: selectedBlock == block.id) {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text(block.title)
                                    .font(.ds(13, .heavy)).foregroundStyle(DS.Glass.ink)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                                Spacer()
                                Text(RunFormat.elapsed(block.duration))
                                    .font(.ds(13, .bold).monospacedDigit()).foregroundStyle(DS.Glass.muted)
                            }
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(DS.Glass.ink.opacity(0.08))
                                    Capsule()
                                        .fill(block.isRest ? Color.white.opacity(0.9) : DS.Colors.stepPalette[0])
                                        .frame(width: max(6, proxy.size.width * block.duration / longest))
                                }
                            }
                            .frame(height: 9)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 28)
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
