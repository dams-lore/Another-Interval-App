// swift-tools-version: 6.0
import PackageDescription

#if TUIST
import ProjectDescription

// Les dépendances externes sont compilées avec la même version minimale d'iOS que l'app :
// certaines déclarent iOS 12, que les Xcode récents refusent (minimum iOS 13).
let packageSettings = PackageSettings(
    productTypes: [:],
    baseSettings: .settings(base: ["IPHONEOS_DEPLOYMENT_TARGET": "18.0"])
)
#endif

// Dépendances externes de l'app (installées par `tuist install`).
let package = Package(
    name: "AnotherIntervalDependencies",
    dependencies: [
        .package(url: "https://github.com/TelemetryDeck/SwiftSDK", from: "2.0.0"),
    ]
)
