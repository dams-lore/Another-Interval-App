import SwiftUI
import CoreText

/// Police Manrope (SIL OFL 1.1) embarquée dans le package, enregistrée au premier usage.
enum ManropeRegistry {
    static let registered: Bool = {
        let files = ["Manrope_400Regular", "Manrope_600SemiBold", "Manrope_700Bold", "Manrope_800ExtraBold"]
        var count = 0
        for file in files {
            guard let url = Bundle.module.url(forResource: file, withExtension: "ttf", subdirectory: "Fonts") else { continue }
            // Une erreur « déjà enregistrée » est sans gravité : on ne la distingue pas des autres.
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            count += 1
        }
        return count == files.count
    }()
}

public extension Font {
    /// Manrope à une taille fixe. Poids pris en charge : 400 (regular), 600 (semibold), 700 (bold), 800 (heavy/black).
    static func ds(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        _ = ManropeRegistry.registered
        return .custom(DSFont.postScriptName(for: weight), fixedSize: size)
    }
}

enum DSFont {
    static func postScriptName(for weight: Font.Weight) -> String {
        switch weight {
        case .heavy, .black: "Manrope-ExtraBold"
        case .bold: "Manrope-Bold"
        case .semibold, .medium: "Manrope-SemiBold"
        default: "Manrope-Regular"
        }
    }
}
