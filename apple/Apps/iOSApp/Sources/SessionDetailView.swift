import SwiftUI
import Domain
import DesignSystem
import FeatureWorkoutRun

/// Détail d'une séance effectuée. Une séance « Every X » affiche son récap set par set.
struct SessionDetailView: View {
    let record: SessionRecord
    let onRedo: () -> Void
    let onClose: () -> Void

    var body: some View {
        if let summary = record.summary {
            EveryXSummaryView(
                workout: record.workout,
                summary: summary,
                shareText: ResultText.share(workout: record.workout, summary: summary),
                onRedo: onRedo,
                onClose: onClose
            )
        } else {
            ZStack {
                DS.Colors.backgroundGradient.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(record.workout.name)
                            .font(.system(size: 30, weight: .heavy)).tracking(-1).foregroundStyle(DS.Colors.textPrimary)
                        Text(record.startedAt.formatted(.dateTime.weekday(.wide).day().month().hour().minute()))
                            .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
                        HStack(spacing: 10) {
                            statCard(RunFormat.elapsed(record.duration), "Durée")
                            statCard("\(record.roundsCompleted)", "Tours")
                            statCard(record.workout.formatLabel, "Format")
                        }
                        RecapCard(header: record.workout.recapHeader, lines: record.workout.recapLines, footnote: nil)
                        redoButton
                        Button(action: onClose) {
                            Text("Fermer")
                                .font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.textPrimary)
                                .frame(maxWidth: .infinity).frame(height: 48)
                                .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
                        }
                    }
                    .padding(20)
                }
            }
        }
    }

    private var redoButton: some View {
        Button(action: onRedo) {
            Text("↻  Redo")
                .font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: 64)
                .background(DS.Colors.accentGreen, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
        }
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

    /// Résumé d'une ligne : « 4/6 sets » pour une séance Every X, sinon la durée.
    static func resultText(for record: SessionRecord) -> String {
        if let summary = record.summary { return "\(summary.completedCount)/\(summary.totalSets) sets" }
        return RunFormat.elapsed(record.duration)
    }
}
