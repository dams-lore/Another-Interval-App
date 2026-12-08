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
                .font(.ds(10, .bold)).tracking(2)
                .foregroundStyle(DS.Glass.muted)
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text("\(index + 1)")
                        .font(.ds(16, .bold)).foregroundStyle(DS.Glass.violet)
                        .frame(width: 20, alignment: .leading)
                    Text(line)
                        .font(.ds(22, .heavy)).tracking(-0.5).foregroundStyle(DS.Glass.ink)
                        .lineLimit(2).minimumScaleFactor(0.7)
                }
            }
            if let footnote {
                Text(footnote)
                    .font(.ds(13)).foregroundStyle(DS.Glass.muted)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 26)
    }
}
