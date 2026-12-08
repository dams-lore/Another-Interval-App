import SwiftUI

/// Design « Liquid Glass » : fond beige à halos violets, cartes en verre, boutons violets.
/// Référence : artefact Design « Splash & Home — fond beige » (artboards 390×844).
public extension DS {
    enum Glass {
        public static let background = Color(hex: 0xF0EFEB)
        public static let surface2 = Color(hex: 0xE8E7E3)
        public static let ink = Color(hex: 0x2A1A24)
        public static let muted = Color(hex: 0x6B5560)
        public static let violet = Color(hex: 0x7050A0)
        public static let violetDark = Color(hex: 0x5A3D86)
        public static let violetLight = Color(hex: 0xD9CBEF)
        public static let separator = Color(hex: 0x2A1A24, opacity: 0.08)
        /// Texte des onglets inactifs.
        public static let tabInactive = Color(hex: 0x5B4650)
        public static let zone5 = Color(hex: 0xC4453F)
        public static let zone4 = Color(hex: 0xC9741F)
        public static let zone3 = Color(hex: 0x4A8A47)
        public static let zone2 = Color(hex: 0x3A6A94)
        public static let zone1 = Color(hex: 0x8E7B93)
    }

    /// Teinte d'une carte en verre : composantes RGB 0-255 et couleur du texte associé (badges de format).
    struct Tint: Sendable, Equatable {
        public let red: Double
        public let green: Double
        public let blue: Double
        public let text: Color
        /// Ombre : par défaut la teinte elle-même (AMRAP : plus foncée).
        public let shadow: Color

        public init(_ red: Double, _ green: Double, _ blue: Double, text: Color, shadow: Color? = nil) {
            self.red = red; self.green = green; self.blue = blue; self.text = text
            self.shadow = shadow ?? Color(.sRGB, red: red / 255, green: green / 255, blue: blue / 255, opacity: 1)
        }

        public func color(_ opacity: Double) -> Color {
            Color(.sRGB, red: red / 255, green: green / 255, blue: blue / 255, opacity: opacity)
        }

        public static let forTime = Tint(112, 80, 160, text: Color(hex: 0x5A3D86))
        public static let amrap = Tint(90, 158, 87, text: Color(hex: 0x34692F), shadow: Color(.sRGB, red: 63 / 255, green: 122 / 255, blue: 60 / 255, opacity: 1))
        public static let intervals = Tint(58, 106, 148, text: Color(hex: 0x2F5A82))
        public static let emom = Tint(194, 124, 58, text: Color(hex: 0x8A5214))
    }
}

// MARK: - Fond à halos

/// Un halo : disque flou violet/mauve placé en absolu derrière le contenu.
public struct Halo: Sendable, Equatable {
    public var x: CGFloat
    public var y: CGFloat
    public var size: CGFloat
    public var color: Color
    public var opacity: Double

    public init(x: CGFloat, y: CGFloat, size: CGFloat, color: Color, opacity: Double) {
        self.x = x; self.y = y; self.size = size; self.color = color; self.opacity = opacity
    }

    private static let a = Color(hex: 0x9B7FCF)
    private static let b = Color(hex: 0xCFA6DC)
    private static let c = Color(hex: 0x8A6CC0)

    /// Trio standard des artboards (positions verticales propres à chaque écran).
    public static func trio(_ top: CGFloat, _ middle: CGFloat, _ bottom: CGFloat) -> [Halo] {
        [
            Halo(x: 215, y: top, size: 230, color: a, opacity: 0.7),
            Halo(x: -90, y: middle, size: 250, color: b, opacity: 0.75),
            Halo(x: 230, y: bottom, size: 220, color: c, opacity: 0.55),
        ]
    }

    public static let home = trio(20, 300, 540)
    public static let activities = trio(40, 330, 600)
    public static let profile = trio(10, 380, 580)
    public static let detail = trio(20, 320, 560)
    public static let flow = trio(20, 300, 540)
    public static let summary = trio(10, 420, 820) + [Halo(x: -70, y: 1180, size: 240, color: b, opacity: 0.7)]
}

/// Fond beige + halos (dégradés radiaux : même rendu qu'un disque flou, bien moins coûteux).
public struct LiquidBackground: View {
    let halos: [Halo]

    public init(halos: [Halo] = Halo.home) {
        self.halos = halos
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            DS.Glass.background
            ForEach(Array(halos.enumerated()), id: \.offset) { _, halo in
                Circle()
                    .fill(RadialGradient(
                        colors: [halo.color.opacity(halo.opacity), halo.color.opacity(halo.opacity * 0.55), halo.color.opacity(0)],
                        center: .center, startRadius: 0, endRadius: halo.size * 0.78
                    ))
                    .frame(width: halo.size * 1.56, height: halo.size * 1.56)
                    .offset(x: halo.x - halo.size * 0.28, y: halo.y - halo.size * 0.28)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Verre

public struct GlassCardModifier: ViewModifier {
    let radius: CGFloat
    let tint: DS.Tint?
    let blur: Bool

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                ZStack {
                    if blur { shape.fill(.ultraThinMaterial) }
                    shape.fill(LinearGradient(
                        colors: tint.map { [$0.color(0.26), Color.white.opacity(0.18)] } ?? [Color.white.opacity(0.6), Color.white.opacity(0.2)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                }
            }
            .overlay {
                shape.strokeBorder(Color.white.opacity(0.75), lineWidth: 1)
            }
            .overlay(alignment: .top) {
                // Reflet du haut (inset 0 1px 0).
                Capsule().fill(Color.white.opacity(0.95)).frame(height: 1).padding(.horizontal, radius * 0.4)
            }
            .clipShape(shape)
            .shadow(color: (tint?.shadow ?? DS.Glass.violet).opacity(tint == nil ? 0.14 : 0.16), radius: tint == nil ? 14 : 10, x: 0, y: tint == nil ? 10 : 8)
    }
}

public extension View {
    /// Carte en verre : `tint` pour une tuile teintée (format), `blur: false` pour les lignes de liste (pas de flou coûteux).
    func glassCard(radius: CGFloat = 24, tint: DS.Tint? = nil, blur: Bool = true) -> some View {
        modifier(GlassCardModifier(radius: radius, tint: tint, blur: blur))
    }

    /// Bouton principal violet (CTA) : dégradé violet, bordure blanche, ombre violette.
    func glassCTA(radius: CGFloat = 28) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(shape.fill(LinearGradient(
                colors: [Color(.sRGB, red: 112 / 255, green: 80 / 255, blue: 160 / 255, opacity: 0.9),
                         Color(.sRGB, red: 150 / 255, green: 118 / 255, blue: 200 / 255, opacity: 0.62)],
                startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(shape.strokeBorder(Color.white.opacity(0.7), lineWidth: 1))
            .shadow(color: DS.Glass.violet.opacity(0.28), radius: 10, x: 0, y: 8)
    }
}

/// Rond en verre (retour, fermer, menu).
public struct GlassIconButton: View {
    let systemName: String
    let size: CGFloat
    let action: () -> Void

    public init(_ systemName: String, size: CGFloat = 42, action: @escaping () -> Void) {
        self.systemName = systemName; self.size = size; self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.ds(15, .bold)).foregroundStyle(DS.Glass.ink)
                .frame(width: size, height: size)
                .background(Circle().fill(LinearGradient(
                    colors: [Color.white.opacity(0.85), Color.white.opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1))
                .shadow(color: DS.Glass.violet.opacity(0.14), radius: 6, x: 0, y: 3)
        }
        .buttonStyle(.plain)
    }
}

/// Pastille de format (« For Time », « AMRAP », « Intervals »).
public struct FormatChip: View {
    let title: String
    let tint: DS.Tint

    public init(_ title: String, tint: DS.Tint) {
        self.title = title; self.tint = tint
    }

    public var body: some View {
        Text(title)
            .font(.ds(11, .bold)).foregroundStyle(tint.text)
            .padding(.horizontal, 11).padding(.vertical, 4)
            .background(tint.color(0.16), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.6), lineWidth: 1))
    }
}

/// Titre d'écran (34/800, interlettrage serré) et titre de section (« eyebrow »).
public struct ScreenTitle: View {
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).font(.ds(34, .heavy)).tracking(-1.5).foregroundStyle(DS.Glass.ink)
    }
}

public struct Eyebrow: View {
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text.uppercased()).font(.ds(10, .bold)).tracking(2).foregroundStyle(DS.Glass.muted)
    }
}

// MARK: - Barre d'onglets flottante

public struct FloatingTabItem: Identifiable, Sendable {
    public let id: Int
    public let title: String
    public let systemImage: String
    public init(id: Int, title: String, systemImage: String) {
        self.id = id; self.title = title; self.systemImage = systemImage
    }
}

/// Capsule en verre teinté violet, onglet actif = pastille de verre blanc.
public struct FloatingTabBar: View {
    let items: [FloatingTabItem]
    @Binding var selection: Int

    public init(items: [FloatingTabItem], selection: Binding<Int>) {
        self.items = items
        _selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let active = selection == item.id
                Button { selection = item.id } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.systemImage).font(.system(size: 20, weight: .regular))
                        Text(item.title).font(.ds(11, active ? .bold : .semibold))
                    }
                    .foregroundStyle(active ? DS.Glass.violetDark : DS.Glass.tabInactive)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .background {
                        if active {
                            Capsule().fill(LinearGradient(
                                colors: [Color.white.opacity(0.85), Color.white.opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.9), lineWidth: 1))
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .frame(height: 68)
        .glassCard(radius: 34, tint: .forTime)
        .padding(.horizontal, 16)
    }
}
