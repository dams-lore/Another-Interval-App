import ProjectDescription
import ProjectDescriptionHelpers

let project = Project(
    name: "AnotherInterval",
    packages: [
        .local(path: "../../Packages/Domain"),
        .local(path: "../../Packages/TimerEngine"),
        .local(path: "../../Packages/DesignSystem"),
        .local(path: "../../Packages/Platform"),
        .local(path: "../../Packages/TestSupport"),
        .local(path: "../../Packages/Backend"),
        .local(path: "../../Packages/DataLayer"),
        .local(path: "../../Packages/Features/FeaturePhotoImport"),
        .local(path: "../../Packages/Features/FeatureWorkoutRun"),
        // SDK de statistiques anonymes : résolu directement par Xcode (l'intégration « externe » de Tuist
        // forçait iOS 12, refusé par les Xcode récents).
        .remote(url: "https://github.com/TelemetryDeck/SwiftSDK", requirement: .upToNextMajor(from: "2.0.0")),
    ],
    targets: [
        .target(
            name: "AnotherInterval",
            destinations: .iOS,
            product: .app,
            bundleId: "app.anotherinterval.ios",
            deploymentTargets: iOSDeploymentTarget,
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "Another Interval",
                "UILaunchScreen": [:],
                "TelemetryDeckAppID": "$(TELEMETRYDECK_APP_ID)",
                "SupabaseHost": "$(SUPABASE_HOST)",
                "SupabasePublishableKey": "$(SUPABASE_PUBLISHABLE_KEY)",
            ]),
            sources: ["Sources/**"],
            resources: ["Resources/**"],
            dependencies: [
                .package(product: "Domain", type: .runtime),
                .package(product: "TimerEngine", type: .runtime),
                .package(product: "DesignSystem", type: .runtime),
                .package(product: "Platform", type: .runtime),
                .package(product: "Backend", type: .runtime),
                .package(product: "DataLayer", type: .runtime),
                .package(product: "FeaturePhotoImport", type: .runtime),
                .package(product: "FeatureWorkoutRun", type: .runtime),
                .package(product: "TelemetryDeck", type: .runtime),
            ],
            settings: appSettings(debug: "Config/Debug.xcconfig", release: "Config/Release.xcconfig")
        ),
        .target(
            name: "AnotherIntervalTests",
            destinations: .iOS,
            product: .unitTests,
            bundleId: "app.anotherinterval.ios.tests",
            deploymentTargets: iOSDeploymentTarget,
            sources: ["Tests/**"],
            dependencies: [
                .target(name: "AnotherInterval"),
                .package(product: "TestSupport", type: .runtime),
            ],
            settings: strictSettings
        ),
    ]
)
