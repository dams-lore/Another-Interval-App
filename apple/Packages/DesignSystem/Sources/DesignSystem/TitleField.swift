import SwiftUI

/// Champ de titre modifiable (grand, sur plusieurs lignes si besoin).
/// La touche « retour » valide au lieu d'ajouter une ligne ; un bouton « OK » est aussi au-dessus du clavier.
public struct TitleField: View {
    @Binding private var text: String
    @FocusState private var focused: Bool
    private let placeholder: String
    private let onCommit: () -> Void

    public init(_ placeholder: String = "Nom de la séance", text: Binding<String>, onCommit: @escaping () -> Void = {}) {
        self.placeholder = placeholder
        _text = text
        self.onCommit = onCommit
    }

    public var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .font(.system(size: 34, weight: .heavy)).tracking(-1)
            .foregroundStyle(DS.Colors.textPrimary)
            .submitLabel(.done)
            .focused($focused)
            .onChange(of: text) { _, newValue in
                guard newValue.contains("\n") else { return }
                text = Self.sanitized(newValue)   // « retour » valide : on retire le saut de ligne
                focused = false
                onCommit()
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") {
                        focused = false
                        onCommit()
                    }
                    .fontWeight(.bold)
                }
            }
    }

    /// Texte sans saut de ligne (collage de plusieurs lignes compris).
    nonisolated static func sanitized(_ value: String) -> String {
        value.replacingOccurrences(of: "\r\n", with: "").replacingOccurrences(of: "\n", with: "")
    }
}
