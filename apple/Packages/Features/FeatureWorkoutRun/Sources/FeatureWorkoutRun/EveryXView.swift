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
                        adjustRow("Sets", value: "\(model.setCount)",
                                  minus: { model.adjustSets(by: -1) }, plus: { model.adjustSets(by: 1) })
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
            Text("SET \(model.setNumber) / \(model.setCount) · ÉTAPE \(model.stepNumber) / \(max(1, model.steps.count))")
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
            Text("SET \(model.setNumber) / \(model.setCount) TENU")
                .font(.system(size: 20, weight: .heavy)).tracking(2).foregroundStyle(Color.white.opacity(0.55))
            Text("Repos")
                .font(.system(size: 38, weight: .heavy)).foregroundStyle(ink)
            bigTimer(model.windowRemainingText, ink: ink)
            Text(restCaption)
                .font(.system(size: 22, weight: .bold)).foregroundStyle(Color.white.opacity(0.55))
                .multilineTextAlignment(.center)
            segments(ink: ink)
        }
        .padding(.horizontal, 20)
    }

    private var restCaption: String {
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
                bigButton("Annuler, set pas fini", resting: true) { model.undoSetCompletion() }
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
            DS.Colors.backgroundGradient.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    BackButton(action: onClose)
                    Text("\(workout.name.uppercased()) TERMINÉE")
                        .font(.system(size: 15, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.accentPurple)
                    HStack(alignment: .lastTextBaseline, spacing: 12) {
                        Text("\(summary.completedCount)/\(summary.totalSets)")
                            .font(.system(size: 84, weight: .heavy)).tracking(-3).foregroundStyle(DS.Colors.textPrimary)
                        Text(averageCaption(summary))
                            .font(.system(size: 18, weight: .medium)).foregroundStyle(DS.Colors.textSecondary)
                    }
                    HStack(spacing: 10) {
                        statCard(summary.bestTime, "Meilleur set")
                        statCard(summary.worstTime, "Pire set")
                        statCard(summary.spread, "Écart")
                    }
                    HStack(spacing: 10) {
                        statCard(summary.totalWorkTime > 0 ? summary.totalWorkTime : nil, "Temps total de travail")
                    }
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
                    // « Copier le résultat » : une action en texte simple, entre le détail des sets et Redo.
                    ShareLink(item: shareText) {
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

    private func averageCaption(_ summary: EveryXSummary) -> String {
        guard let average = summary.averageTime else { return "sets finis" }
        return "sets finis, moyenne \(RunFormat.short(average))"
    }

    private func statCard(_ value: TimeInterval?, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value.map { RunFormat.short($0) } ?? "—")
                .font(.system(size: 30, weight: .heavy).monospacedDigit()).foregroundStyle(DS.Colors.textPrimary)
            Text(title).font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 18))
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
    @ViewBuilder
    private func movementTotalsCard(_ summary: EveryXSummary) -> some View {
        let totals = summary.movementTotals(for: workout)
        if !totals.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text("PAR MOUVEMENT")
                    .font(.system(size: 14, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textSecondary)
                ForEach(totals) { total in
                    Button {
                        selectedSet = nil
                        selectedMovement = (selectedMovement == total.movement) ? nil : total.movement
                    } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 4).fill(color(for: total.movement)).frame(width: 16, height: 16)
                            Text(total.movement)
                                .font(.system(size: 17, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                            Spacer()
                            Text("× \(total.occurrences)")
                                .font(.system(size: 15, weight: .semibold)).foregroundStyle(DS.Colors.textSecondary)
                        }
                        Text(MovementTotalText.parts(for: total).joined(separator: " · "))
                            .font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.textPrimary)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(DS.Colors.accentPurple, lineWidth: selectedMovement == total.movement ? 2 : 0))
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 28))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(DS.Colors.glassBorder, lineWidth: 1))
        }
    }

    private func setBySet(_ summary: EveryXSummary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("SET PAR SET")
                .font(.system(size: 14, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textSecondary)
            HStack(spacing: 14) {
                ForEach(movementNames, id: \.self) { name in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 4).fill(color(for: name)).frame(width: 16, height: 16)
                        Text(name).font(.system(size: 14)).foregroundStyle(DS.Colors.textSecondary)
                    }
                }
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 4).fill(DS.Colors.restBar).frame(width: 16, height: 16)
                    Text("Repos").font(.system(size: 14)).foregroundStyle(DS.Colors.textSecondary)
                }
            }
            ForEach(summary.results) { result in
                row(for: result)
            }
        }
        .padding(18)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(DS.Colors.glassBorder, lineWidth: 1))
    }

    private func row(for result: SetResult) -> some View {
        let isSelected = selectedSet == result.setIndex
        return HStack(alignment: .top, spacing: 12) {
            Text("Set \(result.setIndex + 1)")
                .font(.system(size: 17, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                .frame(width: 56, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                bar(for: result)
                Text(headline(for: result))
                    .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
                if !result.splits.isEmpty {
                    ForEach(Array(result.splits.enumerated()), id: \.offset) { _, split in
                        Text("\(split.movement.lowercased()) \(RunFormat.short(split.duration))" + StepMetricsText.suffix(for: split))
                            .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
                    }
                }
            }
        }
        .padding(6)
        .background(isSelected ? DS.Colors.accentPurple.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
        .onTapGesture {
            guard hrSamples.count >= 2 else { return }
            selectedMovement = nil
            selectedSet = isSelected ? nil : result.setIndex
        }
    }

    private func headline(for result: SetResult) -> String {
        guard let time = result.completionTime, let rest = result.rest else { return "non fini" }
        return "\(RunFormat.short(time)) · repos \(RunFormat.short(rest))"
    }

    private func bar(for result: SetResult) -> some View {
        GeometryReader { proxy in
            HStack(spacing: 1) {
                ForEach(Array(result.splits.enumerated()), id: \.offset) { _, split in
                    Rectangle().fill(color(for: split.movement))
                        .frame(width: proxy.size.width * min(1, split.duration / max(1, result.interval)))
                }
                if result.splits.isEmpty, let time = result.completionTime {
                    Rectangle().fill(DS.Colors.stepPalette[0])
                        .frame(width: proxy.size.width * min(1, time / max(1, result.interval)))
                }
                Rectangle().fill(DS.Colors.restBar)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .frame(height: 22)
    }
}
