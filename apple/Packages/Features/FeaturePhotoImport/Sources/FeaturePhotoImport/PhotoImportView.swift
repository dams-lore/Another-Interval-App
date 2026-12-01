import SwiftUI
import PhotosUI
import Domain
import DesignSystem

/// Import d'une séance par photo (Figma : « Import 1/2/3 » — version fonctionnelle simple, finition design ensuite).
public struct PhotoImportView: View {
    let viewModel: PhotoImportViewModel
    let onStart: (Workout) -> Void
    let onSave: ((Workout) -> Void)?
    let onClose: () -> Void

    @State private var pickerItem: PhotosPickerItem?

    public init(
        viewModel: PhotoImportViewModel,
        onStart: @escaping (Workout) -> Void,
        onSave: ((Workout) -> Void)? = nil,
        onClose: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.onStart = onStart
        self.onSave = onSave
        self.onClose = onClose
    }

    public var body: some View {
        ZStack {
            DS.Colors.backgroundGradient.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Button("Fermer", action: onClose)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(DS.Colors.textPrimary)
                    Spacer()
                }
                content
                Spacer()
            }
            .padding(20)
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await load(item) }
        }
        .task { await viewModel.prepare() }
        // Les séances « Every X » ont déjà leur écran complet avant le départ : on y va directement (une seule validation).
        .onChange(of: viewModel.status) { _, status in
            if case .review(let workout) = status, workout.format == .emom { onStart(workout) }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.status {
        case .idle:
            VStack(alignment: .leading, spacing: 16) {
                Text("Importer une séance")
                    .font(.system(size: 32, weight: .heavy)).foregroundStyle(DS.Colors.textPrimary)
                Text("Choisis la photo d'un tableau ou d'une feuille de séance : l'IA la transforme en séance prête à lancer.")
                    .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
                picker(title: "Choisir une photo")
            }
        case .checking:
            ProgressView().controlSize(.large).frame(maxWidth: .infinity).padding(.top, 60)
        case .needsConsent:
            consentContent
        case .analysing:
            VStack(spacing: 16) {
                ProgressView().controlSize(.large)
                Text("Lecture en cours")
                    .font(.system(size: 28, weight: .heavy)).foregroundStyle(DS.Colors.textPrimary)
                Text("L'IA reconstruit ta séance…")
                    .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
            }
            .frame(maxWidth: .infinity).padding(.top, 60)
        case .review(let workout):
            review(workout)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 16) {
                Text("Import impossible")
                    .font(.system(size: 28, weight: .heavy)).foregroundStyle(DS.Colors.textPrimary)
                Text(message)
                    .font(.system(size: 15)).foregroundStyle(DS.Colors.accentError)
                picker(title: "Essayer avec une autre photo")
            }
        }
    }

    /// Écran de consentement avant le premier envoi d'une photo à l'IA.
    private var consentContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Avant d'importer")
                .font(.system(size: 32, weight: .heavy)).foregroundStyle(DS.Colors.textPrimary)
            VStack(alignment: .leading, spacing: 12) {
                Text("Pour lire ta photo, Another Interval l'envoie à un service d'intelligence artificielle (Anthropic).")
                Text("La photo n'est pas conservée : elle sert uniquement à reconnaître la séance, puis elle est supprimée.")
                Text("Tu peux refuser : l'import par photo ne sera alors pas disponible, mais tu pourras toujours utiliser tes séances.")
            }
            .font(.system(size: 16)).foregroundStyle(DS.Colors.textSecondary)
            Button { Task { await viewModel.acceptConsent() } } label: {
                Text("J'accepte")
                    .font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .background(DS.Colors.accentGreen, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
            }
            Button(action: onClose) {
                Text("Non merci")
                    .font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.textPrimary)
                    .frame(maxWidth: .infinity).frame(height: 48)
                    .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
            }
        }
    }

    private func picker(title: String) -> some View {
        PhotosPicker(selection: $pickerItem, matching: .images) {
            Text(title)
                .font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: 56)
                .background(DS.Colors.accentGreen, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
        }
    }

    private func review(_ workout: Workout) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("Nom de la séance", text: Binding(get: { workout.name }, set: { viewModel.rename($0) }), axis: .vertical)
                .font(.system(size: 34, weight: .heavy)).tracking(-1).foregroundStyle(DS.Colors.textPrimary)
            Text("Touche le titre pour le modifier")
                .font(.system(size: 12)).foregroundStyle(DS.Colors.textTertiary)
            ScrollView {
                RecapCard(header: workout.recapHeader, lines: workout.recapLines, footnote: workout.recapFootnote)
            }
            Button { onStart(workout) } label: {
                Text("Lancer la séance")
                    .font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .background(DS.Colors.accentGreen, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
            }
            if let onSave {
                Button { onSave(workout) } label: {
                    Text("Enregistrer sans lancer")
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.Colors.textPrimary)
                        .frame(maxWidth: .infinity).frame(height: 48)
                        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: DS.Radius.medium))
                }
            }
            Button("Recommencer", action: { pickerItem = nil; viewModel.reset() })
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(DS.Colors.textSecondary)
                .frame(maxWidth: .infinity)
        }
    }

    private func load(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            viewModel.fail("Impossible de lire cette photo.")
            return
        }
        await viewModel.importPhoto(data: ImageEncoding.jpegData(from: data))
    }
}
