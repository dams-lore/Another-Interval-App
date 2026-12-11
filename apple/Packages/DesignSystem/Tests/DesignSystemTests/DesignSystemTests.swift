import Testing
@testable import DesignSystem

@Suite struct DesignSystemTests {
    @Test func moduleNameIsStable() {
        #expect(DesignSystem.moduleName == "DesignSystem")
    }
}

@Suite struct TokensTests {
    @Test func radiiMatchFigma() {
        #expect(DS.Radius.chip == 20)
        #expect(DS.Radius.badge == 12)
        #expect(DS.Radius.small == 14)
        #expect(DS.Radius.medium == 18)
    }
}

@Suite struct TitleFieldTests {
    @Test func returnKeyDoesNotLeaveALineBreakInTheTitle() {
        #expect(TitleField.sanitized("Ma séance\n") == "Ma séance")
        #expect(TitleField.sanitized("Ma\r\nséance") == "Maséance")
        #expect(TitleField.sanitized("Titre normal") == "Titre normal")
    }
}

@Suite struct LiquidGlassTests {
    @Test func manropeIsBundledAndRegistered() {
        #expect(ManropeRegistry.registered)
    }

    @Test func fontWeightsMapToTheBundledFiles() {
        #expect(DSFont.postScriptName(for: .heavy) == "Manrope-ExtraBold")
        #expect(DSFont.postScriptName(for: .bold) == "Manrope-Bold")
        #expect(DSFont.postScriptName(for: .semibold) == "Manrope-SemiBold")
        #expect(DSFont.postScriptName(for: .regular) == "Manrope-Regular")
    }

    @Test func haloTrioHasTheThreeArtboardDiscs() {
        let halos = Halo.home
        #expect(halos.count == 3)
        #expect(halos.map(\.y) == [20, 300, 540])
        #expect(Halo.summary.count == 4)
    }

    @Test func tintComposesTheArtboardRGB() {
        #expect(DS.Tint.intervals.red == 58)
        #expect(DS.Tint.forTime.blue == 160)
    }

    @MainActor @Test func backgroundIsAVerticalBeigeToMauveGradient() {
        let stops = LiquidBackground.stops
        #expect(stops.count == 4)
        #expect(stops.map(\.location) == [0.18, 0.45, 0.72, 1.0])
        #expect(stops.map(\.location) == stops.map(\.location).sorted())
    }
}
