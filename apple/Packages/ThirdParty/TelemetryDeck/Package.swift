// swift-tools-version: 5.9
import PackageDescription

// Copie du SDK TelemetryDeck (MIT, https://github.com/TelemetryDeck/SwiftSDK, version 2.14.2).
// Seule modification : versions minimales de plateforme relevées (l'original déclare iOS 12, que les Xcode récents
// refusent pour le module de ressources). Pour mettre à jour : recopier `Sources/TelemetryDeck` depuis la nouvelle version.
let package = Package(
    name: "TelemetryDeck",
    platforms: [
        .macOS(.v14),
        .iOS("18.0"),
    ],
    products: [
        .library(name: "TelemetryDeck", targets: ["TelemetryDeck"]),
    ],
    targets: [
        .target(
            name: "TelemetryDeck",
            resources: [.copy("PrivacyInfo.xcprivacy")],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
    ]
)
