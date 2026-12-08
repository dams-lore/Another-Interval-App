import SwiftUI
import DesignSystem

/// Éléments communs aux récaps de fin de séance (design Liquid Glass, artboard « Session Summary »).

/// Barre du haut : fermer (rond en verre).
struct SummaryTopBar: View {
    let onClose: () -> Void

    var body: some View {
        HStack {
            GlassIconButton("xmark", size: 42, action: onClose)
            Spacer()
        }
    }
}

/// Petite carte de chiffre (temps total, blocs, format…).
struct SummaryStat: View {
    let value: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(.ds(22, .heavy).monospacedDigit()).tracking(-0.8).foregroundStyle(DS.Glass.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.ds(11)).foregroundStyle(DS.Glass.muted).lineLimit(1)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 22)
    }
}

/// Titre de carte (« PAR MOUVEMENT », « BLOC PAR BLOC »…).
struct SummaryCardTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.ds(11, .bold)).tracking(1.6).foregroundStyle(DS.Glass.muted)
    }
}

/// Partager (bouton principal) et Redo (verre).
struct SummaryActions: View {
    let shareText: String
    let onRedo: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            ShareLink(item: shareText) {
                Text("Partager")
                    .font(.ds(17, .heavy)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 54)
                    .glassCTA(radius: 27)
            }
            if let onRedo {
                Button(action: onRedo) {
                    Text("↻  Redo")
                        .font(.ds(16, .bold)).foregroundStyle(DS.Glass.ink)
                        .frame(maxWidth: .infinity).frame(height: 54)
                        .glassCard(radius: 27, blur: false)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Ligne « tuile » d'une liste de récap (bloc ou set) : fond verre clair, bordure blanche.
struct SummaryTile<Content: View>: View {
    var selected = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(LinearGradient(
                    colors: [Color.white.opacity(0.5), Color.white.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(selected ? DS.Glass.violet : Color.white.opacity(0.7), lineWidth: selected ? 2 : 1)
            )
    }
}
