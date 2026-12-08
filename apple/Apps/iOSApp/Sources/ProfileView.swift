import SwiftUI
import Domain
import DesignSystem

/// Onglet Profile (design Liquid Glass, artboard « Profile »).
struct ProfileView: View {
    let profile: ProfileStore
    let sessions: [SessionRecord]
    var workoutCount: Int = 0

    @State private var showRecords = false

    var body: some View {
        ZStack {
            LiquidBackground(halos: Halo.profile)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ScreenTitle("Profile").padding(.bottom, 20)
                    avatarCard.padding(.bottom, 12)
                    Eyebrow("Stats").padding(.bottom, 10)
                    stats.padding(.bottom, 18)
                    Eyebrow("Personal").padding(.bottom, 10)
                    VStack(spacing: 0) {
                        Button { showRecords = true } label: {
                            row(icon: "figure.run", title: "Running Records", subtitle: profile.runningRecordsSummary, showsChevron: true)
                        }
                        .buttonStyle(.plain)
                        Rectangle().fill(DS.Glass.separator).frame(height: 1)
                        row(icon: "info.circle", title: "About intrvl", subtitle: ProfileView.versionText, showsChevron: false)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 4)
                    .glassCard(radius: 26)
                }
                .padding(.horizontal, 22).padding(.top, 12)
            }
            .contentMargins(.bottom, tabBarInset, for: .scrollContent)
        }
        .fullScreenCover(isPresented: $showRecords) {
            RunningRecordsView(profile: profile, onClose: { showRecords = false })
        }
    }

    // MARK: - Blocs

    private var avatarCard: some View {
        HStack(spacing: 16) {
            Text(ProfileView.initial(for: profile.firstName))
                .font(.ds(26, .heavy))
                .foregroundStyle(Color.white)
                .frame(width: 64, height: 64)
                .glassCTA(radius: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(profile.firstName.isEmpty ? "Athlete" : profile.firstName)
                    .font(.ds(20, .heavy)).tracking(-0.5).foregroundStyle(DS.Glass.ink)
                Text("intrvl athlete")
                    .font(.ds(12)).foregroundStyle(DS.Glass.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .glassCard(radius: 28)
    }

    private var stats: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            stat(value: "\(sessions.count)", label: "Sessions", tint: .forTime)
            stat(value: ProfileView.totalTimeText(seconds: sessions.reduce(0) { $0 + $1.duration }), label: "Total time", tint: .intervals)
            stat(value: "\(workoutCount)", label: "Workouts", tint: .amrap)
            stat(value: ProfileView.favoriteFormat(in: sessions)?.label ?? "—", label: "Favorite format", tint: .forTime)
        }
    }

    private func stat(value: String, label: String, tint: DS.Tint) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.ds(24, .heavy)).tracking(-1).foregroundStyle(DS.Glass.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.ds(11, .semibold)).tracking(0.5).foregroundStyle(DS.Glass.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(radius: 24, tint: tint, blur: false)
    }

    private func row(icon: String, title: String, subtitle: String, showsChevron: Bool) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(DS.Glass.violet)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.ds(14, .bold)).foregroundStyle(DS.Glass.ink)
                Text(subtitle).font(.ds(11)).foregroundStyle(DS.Glass.muted).lineLimit(1)
            }
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(DS.Glass.muted)
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    /// Format le plus fait (égalité : le plus récent des ex æquo).
    static func favoriteFormat(in sessions: [SessionRecord]) -> (format: WorkoutFormat, label: String)? {
        guard !sessions.isEmpty else { return nil }
        let counts = Dictionary(grouping: sessions, by: { $0.workout.format }).mapValues(\.count)
        let best = counts.values.max() ?? 0
        let recent = sessions.sorted { $0.startedAt > $1.startedAt }.first { counts[$0.workout.format] == best }
        return recent.map { ($0.workout.format, $0.workout.formatLabel) }
    }

    // MARK: - Règles d'affichage (testées)

    /// Initiale de l'avatar (« D » pour Damien, « A » sans prénom).
    static func initial(for firstName: String) -> String {
        guard let first = firstName.trimmingCharacters(in: .whitespaces).first else { return "A" }
        return String(first).uppercased()
    }

    /// « 4h20 », « 45 min », « 0 min ».
    static func totalTimeText(seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        if minutes >= 60 { return String(format: "%dh%02d", minutes / 60, minutes % 60) }
        return "\(minutes) min"
    }

    static var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return "v\(version ?? "0.5.0")"
    }
}

/// Records de course. Écran provisoire (pas encore de maquette Figma) : sert à renseigner la VMA et les temps de référence.
struct RunningRecordsView: View {
    let profile: ProfileStore
    let onClose: () -> Void

    @State private var vma = ""
    @State private var five = ""
    @State private var ten = ""
    @State private var fifteen = ""

    var body: some View {
        ZStack {
            LiquidBackground(halos: Halo.flow)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    BackButton(action: onClose)
                    ScreenTitle("Running Records")
                    Text("Ils servent à calculer tes allures cibles (ex. 95 % de ton allure 15 km, 90 % de ta VMA). Vide au départ : renseigne-les quand tu veux.")
                        .font(.ds(13)).foregroundStyle(DS.Glass.muted)

                    field("VMA (km/h)", placeholder: "ex. 15.2", text: $vma, hint: vmaHint)
                    field("5 km", placeholder: "mm:ss, ex. 23:00", text: $five, hint: timeHint(five))
                    field("10 km", placeholder: "mm:ss, ex. 48:30", text: $ten, hint: timeHint(ten))
                    field("15 km", placeholder: "h:mm:ss, ex. 1:25:00", text: $fifteen, hint: timeHint(fifteen))
                }
                .padding(.horizontal, 22).padding(.top, 8).padding(.bottom, 24)
            }
        }
        .onAppear(perform: load)
        .onChange(of: vma) { _, _ in save() }
        .onChange(of: five) { _, _ in save() }
        .onChange(of: ten) { _, _ in save() }
        .onChange(of: fifteen) { _, _ in save() }
    }

    private func field(_ title: String, placeholder: String, text: Binding<String>, hint: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(title)
            TextField(placeholder, text: text)
                .keyboardType(.numbersAndPunctuation)
                .font(.ds(20, .bold)).foregroundStyle(DS.Glass.ink)
                .padding(16)
                .glassCard(radius: 22, blur: false)
            if let hint {
                Text(hint).font(.ds(12)).foregroundStyle(DS.Glass.muted)
            }
        }
    }

    /// Indication sous la VMA : estimée depuis le 5 km tant qu'aucune VMA n'est saisie.
    private var vmaHint: String? {
        let current = RunningRecordsView.makeRunner(vma: vma, five: five, ten: ten, fifteen: fifteen)
        if RunningRecordsView.parseSpeed(vma) != nil { return "Valeur saisie : elle remplace l'estimation." }
        if let estimate = current.vma { return String(format: "Estimée depuis ton 5 km : %.1f km/h (≈ 92 %% de ta vitesse sur 5 km).", estimate) }
        return nil
    }

    private func timeHint(_ text: String) -> String? {
        text.isEmpty || RecordTime.parse(text) != nil ? nil : "Format attendu : mm:ss ou h:mm:ss."
    }

    private func load() {
        let runner = profile.runner
        vma = runner.vmaKmh.map { String(format: "%g", $0) } ?? ""
        five = runner.fiveKSeconds.map(RecordTime.format) ?? ""
        ten = runner.tenKSeconds.map(RecordTime.format) ?? ""
        fifteen = runner.fifteenKSeconds.map(RecordTime.format) ?? ""
    }

    private func save() {
        profile.setRunner(Self.makeRunner(vma: vma, five: five, ten: ten, fifteen: fifteen))
    }

    // MARK: - Conversion des saisies (testée)

    static func parseSpeed(_ text: String) -> Double? {
        guard let value = Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)), value > 0 else { return nil }
        return value
    }

    /// Une saisie vide ou invalide efface le record correspondant.
    static func makeRunner(vma: String, five: String, ten: String, fifteen: String) -> RunnerProfile {
        RunnerProfile(
            vmaKmh: parseSpeed(vma),
            fiveKSeconds: RecordTime.parse(five),
            tenKSeconds: RecordTime.parse(ten),
            fifteenKSeconds: RecordTime.parse(fifteen)
        )
    }
}
