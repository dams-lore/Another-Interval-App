import SwiftUI

/// Bouton « ‹ Back » en haut à gauche des pages ouvertes par-dessus un écran.
public struct BackButton: View {
    let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left").font(.system(size: 15, weight: .bold))
                Text("Back").font(.system(size: 16, weight: .bold))
            }
            .foregroundStyle(DS.Colors.textPrimary)
            .padding(.vertical, 8).padding(.trailing, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
