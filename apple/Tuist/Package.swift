// swift-tools-version: 6.0
import PackageDescription

// Dépendances externes de l'app (installées par `tuist install`).
let package = Package(
    name: "AnotherIntervalDependencies",
    dependencies: [
        .package(url: "https://github.com/TelemetryDeck/SwiftSDK", from: "2.0.0"),
    ]
)
