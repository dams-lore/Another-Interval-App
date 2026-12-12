import ProjectDescription
import ProjectDescriptionHelpers

let project = Project(
    name: "AnotherInterval",
    // Les trois schemes (Debug, AdHoc, Release) sont déclarés à la main plus bas.
    options: .options(automaticSchemesOptions: .disabled),
    packages: [
        .local(path: "../../Packages/Domain"),
        .local(path: "../../Packages/TimerEngine"),
        .local(path: "../../Packages/DesignSystem"),
        .local(path: "../../Packages/Platform"),
        .local(path: "../../Packages/TestSupport"),
        .local(path: "../../Packages/Backend"),
        .local(path: "../../Packages/DataLayer"),
        .local(path: "../../Packages/WearableGarmin"),
        .local(path: "../../Packages/Features/FeaturePhotoImport"),
        .local(path: "../../Packages/Features/FeatureWorkoutRun"),
        // SDK de statistiques anonymes (copie locale : voir Packages/ThirdParty/TelemetryDeck/Package.swift).
        .local(path: "../../Packages/ThirdParty/TelemetryDeck"),
        // Crashlytics (rapports de crash). Pas de Firebase Analytics : les statistiques passent par TelemetryDeck.
        // Firebase 12.x (Swift 6.1) : la CI tourne sur macos-15 (Xcode 16.4). Firebase 13.x exige Swift 6.2 (Xcode 26) :
        // à relever quand la CI passera sur un runner avec Xcode 26.
        .remote(url: "https://github.com/firebase/firebase-ios-sdk", requirement: .upToNextMajor(from: "12.19.0")),
    ],
    // Configurations du projet (les .xcconfig sont rattachés cible par cible, voir appSettings).
    settings: .settings(configurations: [
        .debug(name: "Debug"),
        .release(name: "AdHoc"),
        .release(name: "Release"),
    ]),
    targets: [
        .target(
            name: "AnotherInterval",
            destinations: .iOS,
            product: .app,
            bundleId: "$(APP_BUNDLE_ID)",
            deploymentTargets: iOSDeploymentTarget,
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "Another Interval",
                "UILaunchScreen": ["UIColorName": "LaunchBackground"],
                "NSCameraUsageDescription": "Another Interval utilise l'appareil photo pour photographier le tableau ou la feuille de ta séance et la transformer en séance prête à lancer.",
                "NSLocationWhenInUseUsageDescription": "Another Interval utilise le GPS pendant tes blocs de course pour mesurer la distance parcourue et ta vitesse réelle.",
                "NSBluetoothAlwaysUsageDescription": "Another Interval se connecte à ton capteur de fréquence cardiaque, à ta montre ou à ton rameur Concept2 pour afficher et enregistrer tes données pendant la séance.",
                // Retour de Garmin Connect après le choix de la montre : un schéma par version (= bundle ID),
                // pour que Garmin Connect rouvre la bonne app quand Debug, AdHoc et Release sont installées ensemble.
                "CFBundleURLTypes": [["CFBundleURLSchemes": ["$(PRODUCT_BUNDLE_IDENTIFIER)"]]],
                "LSApplicationQueriesSchemes": ["gcm-ciq"],
                "UIBackgroundModes": ["bluetooth-central"],
                "TelemetryDeckAppID": "$(TELEMETRYDECK_APP_ID)",
                "SupabaseHost": "$(SUPABASE_HOST)",
                "SupabasePublishableKey": "$(SUPABASE_PUBLISHABLE_KEY)",
            ]),
            sources: ["Sources/**"],
            resources: ["Resources/**"],
            // Copie du GoogleService-Info de la configuration + envoi des dSYM à Crashlytics (dernière phase de build).
            scripts: [
                .post(path: "Scripts/firebase.sh", name: "Firebase (config + dSYM Crashlytics)", basedOnDependencyAnalysis: false),
            ],
            dependencies: [
                .package(product: "Domain", type: .runtime),
                .package(product: "TimerEngine", type: .runtime),
                .package(product: "DesignSystem", type: .runtime),
                .package(product: "Platform", type: .runtime),
                .package(product: "Backend", type: .runtime),
                .package(product: "DataLayer", type: .runtime),
                .package(product: "WearableGarmin", type: .runtime),
                .package(product: "FeaturePhotoImport", type: .runtime),
                .package(product: "FeatureWorkoutRun", type: .runtime),
                .package(product: "TelemetryDeck", type: .runtime),
                .package(product: "FirebaseCore", type: .runtime),
                .package(product: "FirebaseCrashlytics", type: .runtime),
            ],
            settings: appSettings(debug: "Config/Debug.xcconfig", adHoc: "Config/AdHoc.xcconfig", release: "Config/Release.xcconfig")
        ),
        .target(
            name: "AnotherIntervalTests",
            destinations: .iOS,
            product: .unitTests,
            bundleId: "$(APP_BUNDLE_ID).tests",
            deploymentTargets: iOSDeploymentTarget,
            sources: ["Tests/**"],
            dependencies: [
                .target(name: "AnotherInterval"),
                .package(product: "TestSupport", type: .runtime),
            ],
            settings: appSettings(debug: "Config/Debug.xcconfig", adHoc: "Config/AdHoc.xcconfig", release: "Config/Release.xcconfig")
        ),
    ],
    schemes: [
        .scheme(
            name: "AnotherInterval-Debug",
            shared: true,
            buildAction: .buildAction(targets: ["AnotherInterval"]),
            testAction: .targets(["AnotherIntervalTests"], configuration: "Debug"),
            runAction: .runAction(configuration: "Debug"),
            archiveAction: .archiveAction(configuration: "Debug"),
            profileAction: .profileAction(configuration: "Release"),
            analyzeAction: .analyzeAction(configuration: "Debug")
        ),
        .scheme(
            name: "AnotherInterval-AdHoc",
            shared: true,
            buildAction: .buildAction(targets: ["AnotherInterval"]),
            testAction: .targets(["AnotherIntervalTests"], configuration: "AdHoc"),
            runAction: .runAction(configuration: "AdHoc"),
            archiveAction: .archiveAction(configuration: "AdHoc"),
            profileAction: .profileAction(configuration: "AdHoc"),
            analyzeAction: .analyzeAction(configuration: "AdHoc")
        ),
        .scheme(
            name: "AnotherInterval-Release",
            shared: true,
            buildAction: .buildAction(targets: ["AnotherInterval"]),
            testAction: .targets(["AnotherIntervalTests"], configuration: "Release"),
            runAction: .runAction(configuration: "Release"),
            archiveAction: .archiveAction(configuration: "Release"),
            profileAction: .profileAction(configuration: "Release"),
            analyzeAction: .analyzeAction(configuration: "Release")
        ),
    ]
)
