import SwiftUI
import Domain
import DesignSystem
import FeatureWorkoutRun

/// Détail d'une séance effectuée. Une séance « Every X » affiche son récap set par set.
struct SessionDetailView: View {
    let record: SessionRecord
    let onClose: () -> Void

    var body: some View {
        if let summary = record.summary {
            EveryXSummaryView(
                workout: record.workout,
                summary: summary,
                shareText: ResultText.share(workout: record.workout, summary: summary),
                onClose: onClose
            )
        } else {
            ZStack {
                DS.Colors.backgroundGradient.ignoresSafeArea()
                VStack(spacing: 16) {
                    Text(record.workout.name)
                        .font(.system(size: 30, weight: .heavy)).foregroundStyle(DS.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                    Text(Self.resultText(for: record))
                        .font(.system(size: 44, weight: .heavy).monospacedDigit()).foregroundStyle(DS.Colors.textPrimary)
                    Text(record.startedAt.formatted(.dateTime.weekday(.wide).day().month().hour().minute()))
                        .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
                    Button(action: onClose) {
                        Text("Fermer")
                            .font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 56)
                            .background(DS.Colors.accentGreen, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
                    }
                    .padding(.top, 12)
                }
                .padding(24)
            }
        }
    }

    /// Résumé d'une ligne : « 4/6 sets » pour une séance Every X, sinon la durée.
    static func resultText(for record: SessionRecord) -> String {
        if let summary = record.summary { return "\(summary.completedCount)/\(summary.totalSets) sets" }
        return RunFormat.elapsed(record.duration)
    }
}
