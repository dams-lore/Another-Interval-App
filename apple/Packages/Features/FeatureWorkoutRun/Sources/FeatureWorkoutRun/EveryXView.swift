import SwiftUI
import Domain
import DesignSystem

/// Parcours « Every X × N » : récap avant départ → set en cours / repos → récap de fin.
/// Référence : docs/design/every-x-run.md (maquettes dans docs/design/reference/every-x/).
public struct EveryXView: View {
    let model: EveryXViewModel
    let onClose: () -> Void

    public init(model: EveryXViewModel, onClose: @escaping () -> Void = {}) {
        self.model = model
        self.onClose = onClose
    }

    public var body: some View {
        Group {
            if !model.hasStarted {
                EveryXSetupView(model: model, onClose: onClose)
            } else if model.isFinished {
                EveryXSummaryView(workout: model.workout, summary: model.summary, shareText: model.shareText, hrSamples: model.hrSamples, onClose: onClose)
            } else {
                EveryXRunView(model: model, onClose: onClose)
            }
        }
        .task { @MainActor in
            // Rafraîchit ~5 fois par seconde ; le temps réel vient des horodatages du moteur.
            while !Task.isCancelled {
                model.refresh()
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }
}

// MARK: - 1. Récap avant départ

struct EveryXSetupView: View {
    let model: EveryXViewModel
    let onClose: () -> Void

    @State private var showHeartRatePicker = false
    @State private var showErgPicker = false

    var body: some View {
        ZStack {
            DS.Colors.backgroundGradient.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        BackButton(action: onClose)
                        Spacer()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        TitleField(text: Binding(get: { model.workout.name }, set: { model.rename($0) }))
                        Text("Touche le titre pour le modifier")
                            .font(.system(size: 12)).foregroundStyle(DS.Colors.textTertiary)
                    }

                    card {
                        Text("MODIFIABLE AVANT LE DÉPART")
                            .font(.system(size: 12, weight: .bold)).tracking(2)
                            .foregroundStyle(DS.Colors.textSecondary)
                        adjustRow("Intervalle", value: RunFormat.short(model.interval),
                                  minus: { model.adjustInterval(by: -30) }, plus: { model.adjustInterval(by: 30) })
                        if model.isOpenEnded {
                            HStack {
                                Text("Sets").font(.system(size: 18, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                                Spacer()
                                Text("jusqu'à l'échec").font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.textSecondary)
                            }
                        } else {
                            adjustRow("Sets", value: "\(model.setCount)",
                                      minus: { model.adjustSets(by: -1) }, plus: { model.adjustSets(by: 1) })
                        }
                        if let labels = model.startChoiceLabels {
                            Picker("Départ", selection: Binding(get: { model.useAlternateStart }, set: { model.useAlternateStart = $0 })) {
                                Text("Départ \(labels.standard)").tag(false)
                                Text("Départ \(labels.alternate)").tag(true)
                            }
                            .pickerStyle(.segmented)
                        }
                    }

                    card {
                        Text(model.workout.recapHeader)
                            .font(.system(size: 12, weight: .bold)).tracking(2)
                            .foregroundStyle(DS.Colors.textSecondary)
                        ForEach(Array(model.stepLines.enumerated()), id: \.offset) { index, line in
                            HStack(spacing: 10) {
                                Text("\(index + 1)")
                                    .font(.system(size: 15, weight: .bold)).foregroundStyle(DS.Colors.textSecondary)
                                    .frame(width: 18, alignment: .leading)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(line)
                                        .font(.system(size: 22, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                                        .lineLimit(2).minimumScaleFactor(0.7)
                                    if let note = model.stepNote(at: index) {
                                        Text(note).font(.system(size: 13)).foregroundStyle(DS.Colors.textSecondary)
                                    }
                                }
                                Spacer(minLength: 4)
                                roundButton("−") { model.adjustStep(at: index, by: -1) }
                                roundButton("+") { model.adjustStep(at: index, by: 1) }
                            }
                        }
                        Text(model.explanationText)
                            .font(.system(size: 14)).foregroundStyle(DS.Colors.textSecondary)
                    }

                    if model.heartRate != nil || model.erg != nil || model.wearable != nil {
                        card {
                            if let source = model.heartRate {
                                DeviceRow(title: "♥  Fréquence cardiaque", source: source, detail: source.bpm.map(String.init)) {
                                    showHeartRatePicker = true
                                }
                            }
                            if let watch = model.wearable {
                                Button { watch.selectDevice() } label: {
                                    HStack {
                                        Text("⌚  Watch")
                                            .font(.system(size: 18, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                                        Spacer()
                                        Text(watch.statusText)
                                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(DS.Colors.accentPurple)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                            if let source = model.erg {
                                DeviceRow(title: "Rameur Concept2", source: source, detail: source.reading?.calories.map { "\($0) cal" }) {
                                    showErgPicker = true
                                }
                            }
                        }
                    }

                    if model.erg != nil {
                        card {
                            Text("DONNÉES AFFICHÉES PENDANT LA SÉANCE")
                                .font(.system(size: 12, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textSecondary)
                            HStack(spacing: 8) {
                                ForEach(ErgMetric.allCases) { metric in
                                    let selected = model.displayMetrics.contains(metric)
                                    Button { model.toggleMetric(metric) } label: {
                                        Text(metric.title)
                                            .font(.system(size: 14, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                                            .foregroundStyle(selected ? Color.white : DS.Colors.textSecondary)
                                            .padding(.horizontal, 12).padding(.vertical, 9)
                                            .background(selected ? DS.Colors.textPrimary : Color.white.opacity(0.4), in: Capsule())
                                    }
                                }
                            }
                            Text("Affichées seulement quand ton téléphone est relié à la machine de l'étape (Row, Ski, Bike). Sinon, tu valides au tap.")
                                .font(.system(size: 13)).foregroundStyle(DS.Colors.textSecondary)
                        }
                    }

                    card {
                        HStack {
                            Text("Départ dans")
                                .font(.system(size: 20, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                                .lineLimit(1).fixedSize()
                            Spacer(minLength: 12)
                            HStack(spacing: 4) {
                                ForEach([5.0, 10.0], id: \.self) { seconds in
                                    Button { model.countdown = seconds } label: {
                                        Text("\(Int(seconds)) s")
                                            .font(.system(size: 18, weight: .bold)).lineLimit(1).fixedSize()
                                            .foregroundStyle(model.countdown == seconds ? Color.white : DS.Colors.textSecondary)
                                            .padding(.horizontal, 18).padding(.vertical, 10)
                                            .background(model.countdown == seconds ? DS.Colors.textPrimary : Color.clear,
                                                        in: RoundedRectangle(cornerRadius: 16))
                                    }
                                }
                            }
                            .padding(4)
                            .background(Color.white.opacity(0.4), in: RoundedRectangle(cornerRadius: 20))
                        }
                        Text("Un tap à la fin de chaque étape : tu obtiens un temps par étape. Touche n'importe où sur l'écran.")
                            .font(.system(size: 14)).foregroundStyle(DS.Colors.textSecondary)
                    }

                    Button { model.start() } label: {
                        Text("Démarrer")
                            .font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 64)
                            .background(DS.Colors.accentGreen, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
                    }
                    Button {
                        model.saveWorkout()
                        onClose()
                    } label: {
                        Text("Enregistrer sans lancer")
                            .font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.textPrimary)
                            .frame(maxWidth: .infinity).frame(height: 48)
                            .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
                    }
                }
                .padding(20)
            }
        }
        .sheet(isPresented: $showHeartRatePicker) {
            if let source = model.heartRate {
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
            if let source = model.erg {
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
            .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 28))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(DS.Colors.glassBorder, lineWidth: 1))
    }

    private func adjustRow(_ title: String, value: String, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 20, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
            Spacer()
            roundButton("−", action: minus)
            Text(value)
                .font(.system(size: 22, weight: .heavy).monospacedDigit()).foregroundStyle(DS.Colors.textPrimary)
                .frame(minWidth: 60)
            roundButton("+", action: plus)
        }
    }

    private func roundButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(symbol)
                .font(.system(size: 22, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                .frame(width: 40, height: 40)
                .background(Color.white.opacity(0.5), in: Circle())
        }
    }
}

// MARK: - 2 & 3. Set en cours et repos

struct EveryXRunView: View {
    let model: EveryXViewModel
    let onClose: () -> Void

    @State private var showErgPicker = false
    @State private var failureDone = 0

    private var ergChipTitle: String {
        if let state = model.erg?.state, case .connected = state { return "Erg ●" }
        return "Erg ○"
    }

    var body: some View {
        let resting = model.isResting
        let ink = (resting && !model.isCountdown) ? DS.Colors.gymBackground : Color.black
        ZStack {
            (model.isCountdown ? DS.Colors.countdownBackground
                : resting ? DS.Colors.restBackground : DS.Colors.gymBackground).ignoresSafeArea()
            VStack(spacing: 0) {
                topBar(resting: resting, ink: ink)
                Spacer()
                if model.isCountdown {
                    countdownContent(ink: ink)
                } else if resting {
                    restContent(ink: ink)
                } else {
                    workContent(ink: ink)
                }
                Spacer()
                badgeRow(resting: resting)
                bottomButtons(resting: resting)
            }
            .padding(.bottom, 12)
        }
        // Taper n'importe où sur l'écran valide l'étape (les boutons gardent la priorité).
        .contentShape(Rectangle())
        .onTapGesture { model.tap() }
        .overlay { if let failure = model.pendingFailure { failureOverlay(failure) } }
        .keepScreenAwake()
        .sheet(isPresented: $showErgPicker) {
            if let source = model.erg {
                DevicePickerView(
                    title: "Rameur Concept2",
                    help: "Sur le moniteur PM5 de la machine : Menu → Connexion → Recherche…, puis touche-le ici. Une seule machine à la fois ; les autres étapes restent au tap.",
                    source: source,
                    connectedDetail: { source.reading?.calories.map { "\($0) cal" } },
                    extraAction: source.canReset ? (title: "Remettre le rameur à zéro", action: { source.resetMachine() }) : nil,
                    onClose: { showErgPicker = false }
                )
            }
        }
    }

    private func topBar(resting: Bool, ink: Color) -> some View {
        HStack {
            pill("Stop", ink: ink, resting: resting) { model.stop(); if !model.hasActivity { onClose() } }  // sinon la vue bascule sur le récap
            Spacer()
            if model.erg != nil {
                Button { showErgPicker = true } label: {
                    Text(ergChipTitle)
                        .font(.system(size: 18, weight: .heavy)).foregroundStyle(ink)
                        .padding(.horizontal, 14).padding(.vertical, 12)
                        .background(pillBackground(resting: resting), in: Capsule())
                }
            }
            if let bpm = model.currentBPM {
                Text("♥ \(bpm)")
                    .font(.system(size: 22, weight: .heavy).monospacedDigit())
                    .foregroundStyle(ink)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(pillBackground(resting: resting), in: Capsule())
            }
            Text(model.totalElapsedText)
                .font(.system(size: 22, weight: .heavy).monospacedDigit())
                .foregroundStyle(ink)
                .padding(.horizontal, 20).padding(.vertical, 12)
                .background(pillBackground(resting: resting), in: Capsule())
        }
        .padding(.horizontal, 16).padding(.top, 8)
    }

    private func pill(_ title: String, ink: Color, resting: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 20, weight: .heavy)).foregroundStyle(ink)
                .padding(.horizontal, 22).padding(.vertical, 12)
                .background(pillBackground(resting: resting), in: Capsule())
        }
    }

    private func pillBackground(resting: Bool) -> Color {
        resting ? Color.white.opacity(0.12) : Color.black.opacity(0.12)
    }

    private func countdownContent(ink: Color) -> some View {
        VStack(spacing: 8) {
            Text("GET READY")
                .font(.system(size: 18, weight: .heavy)).tracking(3).foregroundStyle(ink.opacity(0.6))
            Text(model.countdownText)
                .font(.system(size: 160, weight: .heavy).monospacedDigit()).foregroundStyle(ink)
        }
    }

    private func workContent(ink: Color) -> some View {
        VStack(spacing: 10) {
            Text("\(model.setProgressText) · ÉTAPE \(model.stepNumber) / \(max(1, model.steps.count))")
                .font(.system(size: 20, weight: .heavy)).tracking(2).foregroundStyle(ink.opacity(0.55))
            // Ce qu'il faut faire (« 15 Burpees Over Row », « 12 cal Row ») : en très gros, lisible à bout de bras.
            Text(model.currentStepTitle)
                .font(.system(size: 52, weight: .heavy)).foregroundStyle(ink)
                .multilineTextAlignment(.center).minimumScaleFactor(0.5).lineLimit(2)
            bigTimer(model.windowRemainingText, ink: ink)
            Text("Set en cours \(model.setElapsedText)")
                .font(.system(size: 24, weight: .bold)).foregroundStyle(ink.opacity(0.55))
            if !model.liveMetrics.isEmpty {
                // Données du rameur : valeur en gros, libellé dessous.
                HStack(alignment: .top, spacing: 22) {
                    ForEach(model.liveMetrics) { item in
                        VStack(spacing: 2) {
                            Text(item.value)
                                .font(.system(size: 44, weight: .heavy).monospacedDigit()).foregroundStyle(ink)
                                .lineLimit(1).minimumScaleFactor(0.5)
                            Text(item.metric.title.uppercased())
                                .font(.system(size: 13, weight: .heavy)).tracking(2).foregroundStyle(ink.opacity(0.55))
                        }
                    }
                }
            }
            segments(ink: ink)
        }
        .padding(.horizontal, 20)
    }

    private func restContent(ink: Color) -> some View {
        VStack(spacing: 10) {
            Text(model.isWaitingForStep ? "\(model.setProgressText) · REPOS" : "\(model.setProgressText) TENU")
                .font(.system(size: 20, weight: .heavy)).tracking(2).foregroundStyle(Color.white.opacity(0.55))
            Text("Repos")
                .font(.system(size: 38, weight: .heavy)).foregroundStyle(ink)
            bigTimer(model.restTimerText, ink: ink)
            Text(restCaption)
                .font(.system(size: 22, weight: .bold)).foregroundStyle(Color.white.opacity(0.55))
                .multilineTextAlignment(.center)
            segments(ink: ink)
        }
        .padding(.horizontal, 20)
    }

    private func failureOverlay(_ failure: FailurePrompt) -> some View {
        ZStack {
            DS.Colors.accentError.ignoresSafeArea()
            VStack(spacing: 20) {
                Text("SET \(failure.setIndex + 1) NON FINI")
                    .font(.system(size: 16, weight: .heavy)).tracking(3).foregroundStyle(Color.white.opacity(0.8))
                Text(failure.question)
                    .font(.system(size: 26, weight: .heavy)).foregroundStyle(Color.white).multilineTextAlignment(.center)
                HStack(spacing: 14) {
                    stepperButton("−5") { failureDone = max(0, failureDone - 5) }
                    stepperButton("−1") { failureDone = max(0, failureDone - 1) }
                    Text("\(failureDone)")
                        .font(.system(size: 64, weight: .heavy).monospacedDigit()).foregroundStyle(Color.white).frame(minWidth: 90)
                    stepperButton("+1") { failureDone += 1 }
                    stepperButton("+5") { failureDone += 5 }
                }
                bigButton("Valider mon score", resting: true) { model.resolveFailure(done: Double(failureDone)) }
                Button { model.acknowledgeFinished() } label: {
                    Text("J'avais fini, on continue")
                        .font(.system(size: 18, weight: .bold)).foregroundStyle(Color.white.opacity(0.9)).padding(.vertical, 10)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private func stepperButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 18, weight: .heavy)).foregroundStyle(Color.white)
                .frame(width: 50, height: 50).background(Color.white.opacity(0.2), in: Circle())
        }
    }

    private var restCaption: String {
        if model.isWaitingForStep, let next = model.nextStepTitle { return "À venir : \(next)" }
        var text = "Set en \(model.completionTimeText)"
        if let next = model.nextStepTitle { text += " · prochain : \(next)" }
        return text
    }

    private func bigTimer(_ text: String, ink: Color) -> some View {
        Text(text)
            .font(.system(size: 150, weight: .heavy).monospacedDigit()).tracking(-6)
            .foregroundStyle(ink).minimumScaleFactor(0.5).lineLimit(1)
    }

    private func segments(ink: Color) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(model.segmentStates.enumerated()), id: \.offset) { _, done in
                Capsule().fill(done ? ink : ink.opacity(0.25)).frame(height: 10)
            }
        }
        .padding(.horizontal, 40).padding(.top, 6)
    }

    private func badgeRow(resting: Bool) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(model.badges.enumerated()), id: \.offset) { index, badge in
                Text("\(index + 1)")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(badgeInk(badge, resting: resting))
                    .frame(maxWidth: .infinity).frame(height: 38)
                    .background(badgeBackground(badge, resting: resting), in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 10)
    }

    private func badgeBackground(_ badge: SetBadge, resting: Bool) -> Color {
        switch (badge, resting) {
        case (.current, false): Color.black
        case (.current, true), (.done, true): DS.Colors.gymBackground
        case (.done, false): Color.black.opacity(0.55)
        case (.notFinished, _): DS.Colors.accentError.opacity(0.6)
        case (.todo, false): Color.black.opacity(0.12)
        case (.todo, true): Color.white.opacity(0.12)
        }
    }

    private func badgeInk(_ badge: SetBadge, resting: Bool) -> Color {
        switch (badge, resting) {
        case (.current, false): DS.Colors.gymBackground
        case (.current, true), (.done, true): Color.black
        case (.done, false): DS.Colors.gymBackground
        case (.notFinished, _): Color.white
        case (.todo, false): Color.black.opacity(0.4)
        case (.todo, true): Color.white.opacity(0.4)
        }
    }

    private func bottomButtons(resting: Bool) -> some View {
        HStack(spacing: 12) {
            if model.isCountdown {
                EmptyView()
            } else if resting {
                bigButton(model.undoButtonTitle, resting: true) { model.undoSetCompletion() }
            } else {
                bigButton(model.doneButtonTitle, resting: false) { model.tap() }
            }
            Button { model.togglePause() } label: {
                Text(model.isPaused ? "Reprendre" : "Pause")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(resting ? DS.Colors.gymBackground : Color.black.opacity(0.7))
                    .frame(width: 110, height: 72)
                    .background(resting ? Color.white.opacity(0.12) : Color.black.opacity(0.12), in: RoundedRectangle(cornerRadius: 24))
            }
        }
        .padding(.horizontal, 16)
    }

    private func bigButton(_ title: String, resting: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 26, weight: .heavy))
                .foregroundStyle(resting ? Color.white : DS.Colors.gymBackground)
                .frame(maxWidth: .infinity).frame(height: 72)
                .background(resting ? Color.white.opacity(0.12) : Color.black, in: RoundedRectangle(cornerRadius: 24))
        }
    }
}

// MARK: - 4. Récap de fin

/// Récap de fin d'une séance Every X (pendant la séance et depuis l'historique).
public struct EveryXSummaryView: View {
    let workout: Workout
    let summary: EveryXSummary
    let shareText: String
    let hrSamples: [HRSample]
    let onRedo: (() -> Void)?
    let onClose: () -> Void

    @State private var selectedSet: Int?
    @State private var selectedMovement: String?

    /// `onRedo` : relance la séance telle quelle (affiché seulement depuis l'historique).
    /// `hrSamples` : fréquence cardiaque de la séance (courbe + détail par set en touchant un set).
    public init(
        workout: Workout,
        summary: EveryXSummary,
        shareText: String,
        hrSamples: [HRSample] = [],
        onRedo: (() -> Void)? = nil,
        onClose: @escaping () -> Void
    ) {
        self.workout = workout
        self.summary = summary
        self.shareText = shareText
        self.hrSamples = hrSamples
        self.onRedo = onRedo
        self.onClose = onClose
    }

    public var body: some View {
        ZStack {
            LiquidBackground(halos: Halo.summary)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    SummaryTopBar(onClose: onClose)
                        .padding(.bottom, 6)
                    Text("\(workout.name.uppercased()) TERMINÉE")
                        .font(.ds(11, .bold)).tracking(2).foregroundStyle(DS.Glass.violetDark)
                    HStack(alignment: .lastTextBaseline, spacing: 10) {
                        Text(workout.isOpenEnded ? summary.scoreText : "\(summary.completedCount)/\(summary.totalSets)")
                            .font(.ds(48, .heavy)).tracking(-2).foregroundStyle(DS.Glass.ink)
                        Text(averageCaption(summary))
                            .font(.ds(14)).foregroundStyle(DS.Glass.muted)
                    }
                    .padding(.bottom, 4)
                    HStack(spacing: 8) {
                        SummaryStat(value: summary.bestTime.map { RunFormat.short($0) } ?? "—", title: "Meilleur set")
                        SummaryStat(value: summary.worstTime.map { RunFormat.short($0) } ?? "—", title: "Pire set")
                        SummaryStat(value: summary.spread.map { RunFormat.short($0) } ?? "—", title: "Écart")
                    }
                    SummaryStat(value: summary.totalWorkTime > 0 ? RunFormat.short(summary.totalWorkTime) : "—", title: "Temps total de travail")
                    if hrSamples.count >= 2 {
                        HeartRateCard(
                            samples: hrSamples, interval: workout.effectiveInterval, selectedSet: selectedSet,
                            highlightLabel: selectedMovement?.uppercased(),
                            highlightRanges: selectedMovement.map { summary.ranges(forMovement: $0) } ?? []
                        )
                    } else {
                        HeartRateEmptyCard()
                    }
                    movementTotalsCard(summary)
                    setBySet(summary)
                    SummaryActions(shareText: shareText, onRedo: onRedo)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 24)
            }
        }
    }

    private func averageCaption(_ summary: EveryXSummary) -> String {
        guard let average = summary.averageTime else { return "sets finis" }
        return "sets finis, moyenne \(RunFormat.short(average))"
    }

    private var movementNames: [String] {
        var seen: [String] = []
        for step in workout.steps where !seen.contains(step.movement) { seen.append(step.movement) }
        return seen
    }

    private func color(for movement: String) -> Color {
        let index = movementNames.firstIndex(of: movement) ?? 0
        return DS.Colors.stepPalette[index % DS.Colors.stepPalette.count]
    }

    /// Sous-totaux par mouvement : rameur (temps, calories, distance, allure moyenne), burpees (reps, temps passé)…
    /// Toucher une ligne met ses plages en avant sur la courbe de FC.
    @ViewBuilder
    private func movementTotalsCard(_ summary: EveryXSummary) -> some View {
        let totals = summary.movementTotals(for: workout)
        if !totals.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SummaryCardTitle("PAR MOUVEMENT")
                ForEach(totals) { total in
                    Button {
                        selectedSet = nil
                        selectedMovement = (selectedMovement == total.movement) ? nil : total.movement
                    } label: {
                        SummaryTile(selected: selectedMovement == total.movement) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    RoundedRectangle(cornerRadius: 3).fill(color(for: total.movement)).frame(width: 10, height: 10)
                                    Text(total.movement)
                                        .font(.ds(15, .heavy)).foregroundStyle(DS.Glass.ink)
                                    Spacer()
                                    Text("× \(total.occurrences)")
                                        .font(.ds(13, .bold)).foregroundStyle(DS.Glass.muted)
                                }
                                Text(MovementTotalText.parts(for: total).joined(separator: " · "))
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
    }

    private func setBySet(_ summary: EveryXSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SummaryCardTitle("SET PAR SET")
            HStack(spacing: 14) {
                ForEach(movementNames, id: \.self) { name in
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 2).fill(color(for: name)).frame(width: 9, height: 9)
                        Text(name).font(.ds(11, .semibold)).foregroundStyle(DS.Glass.muted)
                    }
                }
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.9)).frame(width: 9, height: 9)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(DS.Glass.ink.opacity(0.12), lineWidth: 1))
                    Text("Repos").font(.ds(11, .semibold)).foregroundStyle(DS.Glass.muted)
                }
            }
            .padding(.bottom, 2)
            ForEach(summary.results) { result in
                row(for: result)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 28)
    }

    private func row(for result: SetResult) -> some View {
        let isSelected = selectedSet == result.setIndex
        return SummaryTile(selected: isSelected) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 10) {
                    Text("Set \(result.setIndex + 1)")
                        .font(.ds(13, .heavy)).foregroundStyle(DS.Glass.ink)
                        .frame(width: 44, alignment: .leading)
                    bar(for: result)
                }
                Text(detailLine(for: result))
                    .font(.ds(11.5)).lineSpacing(2).foregroundStyle(DS.Glass.muted)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard hrSamples.count >= 2 else { return }
            selectedMovement = nil
            selectedSet = isSelected ? nil : result.setIndex
        }
    }

    /// « 1:28 · repos 1:32 » puis une ligne par étape (« row 0:54 (… m) », « burpees 0:34 »).
    private func detailLine(for result: SetResult) -> String {
        var lines = [headline(for: result)]
        for split in result.splits {
            lines.append("\(split.movement.lowercased()) \(RunFormat.short(split.duration))" + StepMetricsText.suffix(for: split))
        }
        return lines.joined(separator: "\n")
    }

    private func headline(for result: SetResult) -> String {
        guard let time = result.completionTime, let rest = result.rest else { return "non fini" }
        return "\(RunFormat.short(time)) · repos \(RunFormat.short(rest))"
    }

    private func bar(for result: SetResult) -> some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                ForEach(Array(result.splits.enumerated()), id: \.offset) { _, split in
                    Rectangle().fill(color(for: split.movement))
                        .frame(width: proxy.size.width * min(1, split.duration / max(1, result.interval)))
                }
                if result.splits.isEmpty, let time = result.completionTime {
                    Rectangle().fill(DS.Colors.stepPalette[0])
                        .frame(width: proxy.size.width * min(1, time / max(1, result.interval)))
                }
                Rectangle().fill(Color.white.opacity(0.9))
            }
            .clipShape(Capsule())
            .background(Capsule().fill(DS.Glass.ink.opacity(0.08)))
        }
        .frame(height: 9)
    }
}
