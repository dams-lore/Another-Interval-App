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
    @State private var showCamera = false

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
            LiquidBackground(halos: Halo.flow)
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    GlassIconButton("xmark", size: 40, action: onClose)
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
        #if canImport(UIKit)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(
                onCapture: { data in
                    showCamera = false
                    Task { await viewModel.importPhoto(data: ImageEncoding.jpegData(from: data)) }
                },
                onCancel: { showCamera = false }
            )
            .ignoresSafeArea()
        }
        #endif
        .task { await viewModel.prepare() }
        // Les séances « Every X » ont déjà leur écran complet avant le départ : on y va directement (une seule validation).
        .onChange(of: viewModel.status) { _, status in
            if case .review(let workout) = status, workout.format == .emom, viewModel.levelChosen { onStart(workout) }
        }
        // Séance à niveaux : le départ automatique d'un Every X attend le choix du niveau.
        .onChange(of: viewModel.levelChosen) { _, chosen in
            if chosen, case .review(let workout) = viewModel.status, workout.hasVariants, workout.format == .emom { onStart(workout) }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.status {
        case .idle:
            VStack(alignment: .leading, spacing: 16) {
                Text("Importer une séance")
                    .font(.ds(32, .heavy)).foregroundStyle(DS.Glass.ink)
                Text("Prends en photo le tableau ou la feuille de séance, ou choisis une photo de ta photothèque : l'IA la transforme en séance prête à lancer.")
                    .font(.ds(15)).foregroundStyle(DS.Glass.muted)
                photoSources(retry: false)
            }
        case .checking:
            ProgressView().controlSize(.large).frame(maxWidth: .infinity).padding(.top, 60)
        case .needsConsent:
            consentContent
        case .analysing:
            VStack(spacing: 16) {
                ProgressView().controlSize(.large)
                Text("Lecture en cours")
                    .font(.ds(28, .heavy)).foregroundStyle(DS.Glass.ink)
                Text("L'IA reconstruit ta séance…")
                    .font(.ds(15)).foregroundStyle(DS.Glass.muted)
            }
            .frame(maxWidth: .infinity).padding(.top, 60)
        case .review(let workout):
            if viewModel.needsLevelChoice { levelChoice(workout) } else { review(workout) }
        case .failed(let message):
            VStack(alignment: .leading, spacing: 16) {
                Text("Import impossible")
                    .font(.ds(28, .heavy)).foregroundStyle(DS.Glass.ink)
                Text(message)
                    .font(.ds(15)).foregroundStyle(DS.Colors.accentError)
                photoSources(retry: true)
            }
        }
    }

    /// Écran de consentement avant le premier envoi d'une photo à l'IA.
    private var consentContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Avant d'importer")
                .font(.ds(32, .heavy)).foregroundStyle(DS.Glass.ink)
            VStack(alignment: .leading, spacing: 12) {
                Text("Pour lire ta photo, Another Interval l'envoie à un service d'intelligence artificielle (Anthropic).")
                Text("La photo n'est pas conservée : elle sert uniquement à reconnaître la séance, puis elle est supprimée.")
                Text("Tu peux refuser : l'import par photo ne sera alors pas disponible, mais tu pourras toujours utiliser tes séances.")
            }
            .font(.ds(16)).foregroundStyle(DS.Glass.muted)
            Button { Task { await viewModel.acceptConsent() } } label: {
                Text("J'accepte")
                    .font(.ds(18, .bold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .glassCTA(radius: 28)
            }
            Button(action: onClose) {
                Text("Non merci")
                    .font(.ds(16, .semibold)).foregroundStyle(DS.Glass.ink)
                    .frame(maxWidth: .infinity).frame(height: 48)
                    .glassCard(radius: 24, blur: false)
            }
        }
    }

    /// Deux façons d'ajouter la séance : photographier le tableau (si l'appareil photo est disponible) ou choisir une photo existante.
    private func photoSources(retry: Bool) -> some View {
        let hasCamera = CameraSupport.isAvailable
        return VStack(spacing: 12) {
            if hasCamera {
                Button { showCamera = true } label: {
                    Label(retry ? "Reprendre une photo" : "Prendre une photo", systemImage: "camera.fill")
                        .font(.ds(18, .bold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 56)
                        .glassCTA(radius: 28)
                }
            }
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label(retry ? "Choisir une autre photo" : "Choisir dans la photothèque", systemImage: "photo.on.rectangle")
                    .font(.ds(18, .bold))
                    .foregroundStyle(hasCamera ? DS.Glass.ink : .white)
                    .frame(maxWidth: .infinity).frame(height: 56)
            }
            .importButton(primary: !hasCamera)
        }
    }

    /// « Quel niveau ? » : un bouton par niveau (2 niveaux = 2 boutons, 3 = 3…), avec ses valeurs.
    private func levelChoice(_ workout: Workout) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(workout.name)
                .font(.ds(13, .semibold)).foregroundStyle(DS.Glass.muted)
            Text("Quel niveau ?")
                .font(.ds(32, .heavy)).foregroundStyle(DS.Glass.ink)
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(Array(workout.variants.enumerated()), id: \.offset) { index, variant in
                        let lines = workout.selectingVariant(at: index).recapSections.first?.lines ?? []
                        Button { viewModel.selectLevel(index) } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(variant.label)
                                    .font(.ds(20, .heavy)).foregroundStyle(DS.Glass.ink)
                                ForEach(lines, id: \.self) { line in
                                    Text(line).font(.ds(14, .semibold)).foregroundStyle(DS.Glass.muted)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(18)
                            .glassCard(radius: 24)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Button("Recommencer", action: { pickerItem = nil; viewModel.reset() })
                .font(.ds(15, .semibold)).foregroundStyle(DS.Glass.muted)
                .frame(maxWidth: .infinity)
        }
    }

    private func review(_ workout: Workout) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            TitleField(text: Binding(get: { workout.name }, set: { viewModel.rename($0) }))
            Text("Touche le titre pour le modifier")
                .font(.ds(12)).foregroundStyle(DS.Glass.muted)
            ScrollView {
                ForEach(Array(workout.recapSections.enumerated()), id: \.offset) { _, section in
                    RecapCard(header: section.header, lines: section.lines, footnote: section.footnote)
                }
                ForEach(workout.consistencyWarnings, id: \.self) { warning in
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.ds(14, .semibold))
                        .foregroundStyle(DS.Colors.accentOrange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Button { onStart(workout) } label: {
                Text("Lancer la séance")
                    .font(.ds(18, .bold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .glassCTA(radius: 28)
            }
            if let onSave {
                Button { onSave(workout) } label: {
                    Text("Enregistrer sans lancer")
                        .font(.ds(16, .semibold)).foregroundStyle(DS.Glass.ink)
                        .frame(maxWidth: .infinity).frame(height: 48)
                        .glassCard(radius: 24, blur: false)
                }
            }
            Button("Recommencer", action: { pickerItem = nil; viewModel.reset() })
                .font(.ds(15, .semibold)).foregroundStyle(DS.Glass.muted)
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

@MainActor private extension View {
    /// Bouton principal (violet) ou secondaire (verre) de l'import.
    @ViewBuilder
    func importButton(primary: Bool) -> some View {
        if primary { glassCTA(radius: 28) } else { glassCard(radius: 24, blur: false) }
    }
}
