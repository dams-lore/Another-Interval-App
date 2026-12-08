// swift-tools-version: 6.0
import PackageDescription

// Lien avec la montre Garmin via le SDK « Connect IQ Mobile » (binaire fourni par Garmin).
// Pas de dossier Tests : le code ne tourne qu'avec Garmin Connect Mobile et une vraie montre ;
// la logique testable (message, actions) vit dans Domain/Wearable.swift.
let package = Package(
    name: "WearableGarmin",
    platforms: [.iOS(.v18)],
    products: [.library(name: "WearableGarmin", targets: ["WearableGarmin"])],
    dependencies: [
        .package(path: "../Domain"),
        .package(url: "https://github.com/garmin/connectiq-companion-app-sdk-ios", from: "1.8.0"),
    ],
    targets: [
        .target(name: "WearableGarmin", dependencies: [
            .product(name: "Domain", package: "Domain"),
            .product(name: "ConnectIQ", package: "connectiq-companion-app-sdk-ios"),
        ]),
    ]
)
