import SwiftUI
import Domain
import DesignSystem

/// Onglet Profile (Figma « Profile », sans emoji : icônes système). Polices : Manrope n'est pas encore embarquée.
struct ProfileView: View {
    let profile: ProfileStore
    let sessions: [SessionRecord]

    @State private var showRecords = false

    var body: some View {
        ZStack {
            DS.Colors.backgroundGradient.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Profile")
                        .font(.system(size: 34, weight: .heavy)).tracking(-1.5)
                        .foregroundStyle(DS.Colors.textPrimary)
                    avatarCard
                    stats
                    group("PERSONAL") {
                        Button { showRecords = true } label: {
                            row(icon: "figure.run", title: "Running Records", subtitle: profile.runningRecordsSummary, showsChevron: true)
                        }
                        .buttonStyle(.plain)
                    }
                    group("APP") {
                        row(icon: "info.circle", title: "About intrvl", subtitle: ProfileView.versionText, showsChevron: false)
                    }
                }
                .padding(.horizontal, 22).padding(.top, 16).padding(.bottom, 24)
            }
        }
        .fullScreenCover(isPresented: $showRecords) {
            RunningRecordsView(profile: profile, onClose: { showRecords = false })
        }
    }

    // MARK: - Blocs

    private var avatarCard: some View {
        HStack(spacing: 18) {
            Text(ProfileView.initial(for: profile.firstName))
                .font(.system(size: 28, weight: .heavy)).tracking(-1)
                .foregroundStyle(Color.white)
                .frame(width: 64, height: 64)
                .background(DS.Colors.accentPurple.opacity(0.55), in: Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.5), lineWidth: 2))
            VStack(alignment: .leading, spacing: 2) {
                Text(profile.firstName.isEmpty ? "Athlete" : profile.firstName)
                    .font(.system(size: 22, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                Text("intrvl athlete")
                    .font(.system(size: 12)).foregroundStyle(DS.Colors.textTertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.xl))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.xl).stroke(DS.Colors.glassBorder, lineWidth: 1))
    }

    private var stats: some View {
        HStack(spacing: 12) {
            stat(value: "\(sessions.count)", label: "SESSIONS")
            stat(value: ProfileView.totalTimeText(seconds: sessions.reduce(0) { $0 + $1.duration }), label: "TOTAL TIME")
        }
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 24, weight: .heavy)).tracking(-0.5).foregroundStyle(DS.Colors.textPrimary)
            Text(label).font(.system(size: 10, weight: .semibold)).tracking(1).foregroundStyle(DS.Colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.chip))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.chip).stroke(DS.Colors.glassBorder, lineWidth: 1))
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 10, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textTertiary)
            content()
        }
    }

    private func row(icon: String, title: String, subtitle: String, showsChevron: Bool) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(DS.Colors.accentPurple)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                Text(subtitle).font(.system(size: 12)).foregroundStyle(DS.Colors.textTertiary).lineLimit(1)
            }
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(DS.Colors.textFaint)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.medium).stroke(DS.Colors.glassBorder, lineWidth: 1))
        .contentShape(Rectangle())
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
            DS.Colors.backgroundGradient.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    BackButton(action: onClose)
                    Text("Running Records")
                        .font(.system(size: 34, weight: .heavy)).tracking(-1.5).foregroundStyle(DS.Colors.textPrimary)
                    Text("Ils servent à calculer tes allures cibles (ex. 95 % de ton allure 15 km, 90 % de ta VMA). Vide au départ : renseigne-les quand tu veux.")
                        .font(.system(size: 13)).foregroundStyle(DS.Colors.textSecondary)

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
            Text(title.uppercased()).font(.system(size: 10, weight: .bold)).tracking(2).foregroundStyle(DS.Colors.textTertiary)
            TextField(placeholder, text: text)
                .keyboardType(.numbersAndPunctuation)
                .font(.system(size: 20, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                .padding(16)
                .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
                .overlay(RoundedRectangle(cornerRadius: DS.Radius.medium).stroke(DS.Colors.glassBorder, lineWidth: 1))
            if let hint {
                Text(hint).font(.system(size: 12)).foregroundStyle(DS.Colors.textTertiary)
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
