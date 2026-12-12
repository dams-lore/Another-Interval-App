import Foundation
import FirebaseCore
import FirebaseCrashlytics

/// Rapports de crash (Firebase Crashlytics).
/// Sans `GoogleService-Info.plist` dans l'app (build sans Firebase) ou en Debug, rien n'est envoyé.
///
/// Test en Debug (arguments de lancement, sans effet en AdHoc et Release) :
/// - `-crashlytics-debug` : envoie quand même les rapports ;
/// - `-crashlytics-crash-test` : provoque un crash volontaire 2 secondes après le lancement.
/// Relancer l'app ensuite (sans débogueur) : le rapport part au lancement suivant.
enum CrashReporting {
    static let forceCollectionArgument = "-crashlytics-debug"
    static let crashTestArgument = "-crashlytics-crash-test"

    /// Le SDK ne démarre que si le fichier de configuration est présent et qu'il n'est pas déjà démarré.
    static func canStart(hasConfigFile: Bool, alreadyStarted: Bool) -> Bool {
        hasConfigFile && !alreadyStarted
    }

    /// Les crashs de développement (Debug) ne sont pas envoyés, sauf demande explicite par argument de lancement.
    static func shouldCollect(isDebugBuild: Bool, arguments: [String] = []) -> Bool {
        !isDebugBuild || arguments.contains(forceCollectionArgument)
    }

    /// Le crash volontaire n'existe qu'en Debug.
    static func shouldCrashForTest(isDebugBuild: Bool, arguments: [String]) -> Bool {
        isDebugBuild && arguments.contains(crashTestArgument)
    }

    static func start(arguments: [String] = ProcessInfo.processInfo.arguments) {
        let hasConfig = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
        guard canStart(hasConfigFile: hasConfig, alreadyStarted: FirebaseApp.app() != nil) else { return }
        FirebaseApp.configure()
        #if DEBUG
        let isDebug = true
        #else
        let isDebug = false
        #endif
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(shouldCollect(isDebugBuild: isDebug, arguments: arguments))
        if shouldCrashForTest(isDebugBuild: isDebug, arguments: arguments) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                fatalError("Crash de test Crashlytics (argument -crashlytics-crash-test)")
            }
        }
    }
}
