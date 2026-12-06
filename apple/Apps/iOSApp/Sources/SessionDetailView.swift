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
                hrSamples: record.hrSamples,
                onRedo: onRedo,
                onClose: onClose
            )
        } else {
            // Récap commun à tous les formats : temps, courbe de FC, bloc par bloc.
            SessionSummaryView(record: record, onRedo: onRedo, onClose: onClose)
        }
    }

    /// Résumé d'une ligne : « 4/6 sets » pour une séance Every X, sinon la durée.
    static func resultText(for record: SessionRecord) -> String {
        if let summary = record.summary { return "\(summary.completedCount)/\(summary.totalSets) sets" }
        return RunFormat.elapsed(record.duration)
    }
}
