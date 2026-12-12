import Foundation
import FirebaseCore
import FirebaseCrashlytics

/// Rapports de crash (Firebase Crashlytics).
/// Sans `GoogleService-Info.plist` dans l'app (build sans Firebase) ou en Debug, rien n'est envoyé.
enum CrashReporting {
    /// Le SDK ne démarre que si le fichier de configuration est présent et qu'il n'est pas déjà démarré.
    static func canStart(hasConfigFile: Bool, alreadyStarted: Bool) -> Bool {
        hasConfigFile && !alreadyStarted
    }

    /// Les crashs de développement (Debug) ne sont pas envoyés.
    static func shouldCollect(isDebugBuild: Bool) -> Bool {
        !isDebugBuild
    }

    static func start() {
        let hasConfig = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
        guard canStart(hasConfigFile: hasConfig, alreadyStarted: FirebaseApp.app() != nil) else { return }
        FirebaseApp.configure()
        #if DEBUG
        let isDebug = true
        #else
        let isDebug = false
        #endif
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(shouldCollect(isDebugBuild: isDebug))
    }
}
