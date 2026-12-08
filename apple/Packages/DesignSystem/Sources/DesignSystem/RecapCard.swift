import SwiftUI

/// Fiche de synthèse d'une séance : en-tête, étapes numérotées en gros, phrase d'explication.
/// Référence : docs/design/reference/every-x/01-recap-avant-depart.jpg (artefact de Dams).
public struct RecapCard: View {
    let header: String
    let lines: [String]
    let footnote: String?

    public init(header: String, lines: [String], footnote: String? = nil) {
        self.header = header
        self.lines = lines
        self.footnote = footnote
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(header)
                .font(.system(size: 13, weight: .bold)).tracking(2)
                .foregroundStyle(DS.Colors.textSecondary)
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text("\(index + 1)")
                        .font(.system(size: 16, weight: .bold)).foregroundStyle(DS.Colors.textSecondary)
                        .frame(width: 20, alignment: .leading)
                    Text(line)
                        .font(.system(size: 24, weight: .bold)).foregroundStyle(DS.Colors.textPrimary)
                        .lineLimit(2).minimumScaleFactor(0.7)
                }
            }
            if let footnote {
                Text(footnote)
                    .font(.system(size: 15)).foregroundStyle(DS.Colors.textSecondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Colors.glass, in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(DS.Colors.glassBorder, lineWidth: 1))
    }
}
