import SwiftUI
import Domain
import TimerEngine
import DesignSystem

/// Écran de séance (Figma : « Run — Compact (Intervals) » et « Run — Gym Mode »).
/// Polices : Manrope n'est pas encore embarquée, police système en attendant.
public struct RunView: View {
    let viewModel: RunViewModel
    let partLabel: String?
    let onStart: (() -> Void)?
    let onStop: (() -> Void)?
    let onClose: () -> Void

    /// `onStart` / `onStop` : à fournir quand une autre entité pilote la séance (séance en plusieurs parties).
    public init(
        viewModel: RunViewModel,
        partLabel: String? = nil,
        onStart: (() -> Void)? = nil,
        onStop: (() -> Void)? = nil,
        onClose: @escaping () -> Void = {}
    ) {
        self.viewModel = viewModel
        self.partLabel = partLabel
        self.onStart = onStart
        self.onStop = onStop
        self.onClose = onClose
    }

    public var body: some View {
        let counting = viewModel.isCountdown
        // Un seul écran de séance : fond vert (encre noire). Pendant le compte à rebours : fond rose « Get Ready ».
        ZStack {
            if counting {
                DS.Colors.countdownBackground.ignoresSafeArea()
            } else {
                DS.Colors.gymBackground.ignoresSafeArea()
            }
            VStack(alignment: .leading, spacing: 0) {
                topBar
                if counting { countdownContent } else { mainContent }
                Spacer(minLength: 8)
                if !counting { progressBar }
                controls
            }
            .padding(.bottom, 12)
        }
        .keepScreenAwake()
        .task { @MainActor in
            // Rafraîchit l'affichage ~5 fois par seconde ; le temps réel vient des horodatages du moteur.
            while !Task.isCancelled {
                viewModel.refresh()
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    private func startRun() {
        if let onStart { onStart() } else { viewModel.start() }
    }

    private func stopRun() {
        if let onStop { onStop() } else { viewModel.stop() }
    }

    /// Un seul style d'écran (vert, encre noire) : les helpers de style n'ont plus qu'une variante.
    private var gym: Bool { true }

    // MARK: - Barre du haut

    private var topBar: some View {
        HStack(spacing: 6) {
            // Avec `onStop` (séance pilotée de l'extérieur), c'est l'hôte qui affiche le récap ; sinon on ferme.
            Button(action: { stopRun(); if onStop == nil { onClose() } }) {
                Text("■  Stop")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(Color.black.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.Radius.chip))
            }
            Spacer()
            if let partLabel { topPill(partLabel) }
            topPill(viewModel.roundText)
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 4)
    }

    private func topPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .heavy))
            .foregroundStyle(DS.Colors.gymBackground)
            .padding(.horizontal, 14).padding(.vertical, 7)
            .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: DS.Radius.chip))
    }

    /// Une ligne par exercice, centrée ; l'exercice en cours est en gras et plus gros (AMRAP).
    private func exerciseList(gym: Bool) -> some View {
        let lines = viewModel.exerciseLines
        let highlighted = viewModel.highlightedStepIndex
        let ink = gym ? Color.black : DS.Colors.textPrimary
        return VStack(spacing: 8) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                let isCurrent = highlighted == nil || highlighted == index
                Text(line)
                    .font(.system(size: isCurrent ? 32 : 22, weight: isCurrent ? .heavy : .semibold))
                    .foregroundStyle(ink.opacity(isCurrent ? 1 : 0.4))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Compte à rebours

    private var countdownContent: some View {
        VStack(spacing: 8) {
            Spacer()
            Text("GET READY")
                .font(.system(size: 22, weight: .heavy)).tracking(3)
                .foregroundStyle(Color.black.opacity(0.6))
            Text(viewModel.mainTimerText)
                .font(.system(size: 170, weight: .heavy).monospacedDigit())
                .foregroundStyle(Color.black)
                .minimumScaleFactor(0.5).lineLimit(1)
            Text(viewModel.workout.name)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.black.opacity(0.55))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Écran de séance

    private var mainContent: some View {
        VStack(spacing: 8) {
            Text(viewModel.totalTimerText)
                .font(.system(size: 32, weight: .bold).monospacedDigit())
                .foregroundStyle(Color.black.opacity(0.35))
                .padding(.top, 40)
            Capsule().fill(Color.black.opacity(0.15)).frame(width: 48, height: 2)
            Text(viewModel.mainTimerText)
                .font(.system(size: 120, weight: .heavy).monospacedDigit())
                .tracking(-6)
                .foregroundStyle(Color.black)
                .minimumScaleFactor(0.5).lineLimit(1)
            Spacer(minLength: 24)
            if viewModel.showsExerciseList {
                VStack(spacing: 10) {
                    Text(viewModel.blockCounterText)
                        .font(.system(size: 13, weight: .bold)).tracking(2)
                        .foregroundStyle(Color.black.opacity(0.5))
                    exerciseList(gym: true)
                }
                .padding(.horizontal, 20)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text(viewModel.blockCounterText)
                        .font(.system(size: 13, weight: .bold)).tracking(2)
                        .foregroundStyle(Color.black.opacity(0.5))
                    Text(viewModel.blockTitle)
                        .font(.system(size: 32, weight: .heavy))
                        .foregroundStyle(Color.black)
                    ForEach(viewModel.blockLines, id: \.self) { line in
                        Text(line)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Color.black.opacity(0.6))
                    }
                    paceInfo(primary: Color.black, secondary: Color.black.opacity(0.6))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 28)
            }
        }
        .overlay(alignment: .bottomTrailing) { heartRateBadge }
    }

    /// FC en direct, en bas à droite (en miroir de la distance / des reps à gauche), pour tous les formats.
    @ViewBuilder
    private var heartRateBadge: some View {
        if let bpm = viewModel.currentBPM {
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(bpm)")
                    .font(.system(size: 44, weight: .heavy).monospacedDigit()).foregroundStyle(Color.black)
                Text("♥ BPM")
                    .font(.system(size: 12, weight: .bold)).tracking(2).foregroundStyle(Color.black.opacity(0.55))
            }
            .padding(.trailing, 28)
        }
    }

    // MARK: - Progression et commandes

    @ViewBuilder
    private var progressBar: some View {
        if let overall = viewModel.overallProgress {
            HStack(spacing: 12) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(gym ? Color.black.opacity(0.12) : Color.white.opacity(0.45))
                        Capsule()
                            .fill(gym ? Color.black : DS.Colors.accentGreen)
                            .frame(width: proxy.size.width * Double(overall.done) / Double(max(1, overall.total)))
                    }
                }
                .frame(height: 6)
                Text("\(overall.done) / \(overall.total)")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(gym ? Color.black.opacity(0.45) : DS.Colors.textSecondary)
            }
            .padding(.horizontal, 24).padding(.vertical, 10)
        }
    }

    @ViewBuilder
    private var controls: some View {
        let phase = viewModel.state.phase
        VStack(spacing: 12) {
            if phase == .idle {
                bigButton("▶  Démarrer", gym: gym) { startRun() }
            } else if viewModel.isFinished {
                bigButton("Terminé", gym: gym) { onClose() }
            } else if viewModel.isCountdown {
                // Compte à rebours : seulement la pause, en bas à droite.
                HStack { Spacer(); pauseButton(gym: true) }
            } else {
                HStack(spacing: 10) {
                    if viewModel.canUndo {
                        Button { viewModel.undo() } label: {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(gym ? Color.black : DS.Colors.textPrimary)
                                .frame(width: gym ? 44 : 52, height: gym ? 52 : 64)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Annuler le dernier tap")
                    }
                    bigButton(viewModel.advanceLabel, gym: gym) { viewModel.advance() }
                    pauseButton(gym: gym)
                }
            }
        }
        .padding(.horizontal, 20)
    }

    private func bigButton(_ title: String, gym: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: gym ? 16 : 20, weight: .bold))
                .foregroundStyle(gym ? DS.Colors.gymBackground : Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: gym ? 52 : 80)
                .background(gym ? Color.black.opacity(0.88) : DS.Colors.accentGreen,
                            in: RoundedRectangle(cornerRadius: gym ? DS.Radius.small : DS.Radius.medium))
        }
    }

    private func pauseButton(gym: Bool) -> some View {
        // Icône système (deux barres) sans fond : plus de pastille ni d'emoji.
        Button { viewModel.togglePause() } label: {
            Image(systemName: viewModel.state.phase == .paused ? "play.fill" : "pause.fill")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(gym ? Color.black : DS.Colors.textPrimary)
                .frame(width: gym ? 52 : 64, height: gym ? 52 : 64)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(viewModel.state.phase == .paused ? "Reprendre" : "Pause")
    }

    // MARK: - Texte du chrono

    private func timerText(_ text: String, size: CGFloat, minutesWeight: Font.Weight, secondsWeight: Font.Weight) -> some View {
        let parts = text.split(separator: ":", maxSplits: 1).map(String.init)
        let minutes = parts.first ?? "00"
        let seconds = parts.count > 1 ? parts[1] : "00"
        return HStack(spacing: 0) {
            Text(minutes + ":").font(.system(size: size, weight: minutesWeight).monospacedDigit())
            Text(seconds).font(.system(size: size, weight: secondsWeight).monospacedDigit())
        }
        .foregroundStyle(DS.Colors.textPrimary)
    }

    /// Distance parcourue, vitesse cible (d'après le profil) et vitesse réelle (GPS) pendant un bloc de course.
    @ViewBuilder
    private func paceInfo(primary: Color, secondary: Color) -> some View {
        if viewModel.showsPace {
            VStack(alignment: .leading, spacing: 4) {
                if let distance = viewModel.distanceProgressText {
                    Text(distance).font(.system(size: 22, weight: .heavy)).foregroundStyle(primary)
                }
                if let target = viewModel.targetPaceText {
                    Text("Cible  \(target)").font(.system(size: 15, weight: .semibold)).foregroundStyle(secondary)
                }
                if viewModel.locationDenied {
                    Text("Position refusée : active-la dans Réglages pour voir ta vitesse.")
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(secondary)
                } else {
                    Text("Réel  \(viewModel.realPaceText ?? "…")").font(.system(size: 15, weight: .semibold)).foregroundStyle(primary)
                }
            }
            .padding(.top, 6)
        }
    }
}
