# T-022 — Statistiques anonymes (TelemetryDeck) et manifeste de confidentialité

- **Statut** : en cours (code écrit, non compilé)
- **Priorité** : P1
- **Type** : feat
- **Dépend de** : T-017

## Fait
- Domain : `AnalyticsEvent` (formats et chiffres uniquement : jamais de nom de séance, d'identifiant ni de contenu de photo), protocole `AnalyticsService`, `NoAnalytics` ; faux `RecordingAnalytics` dans TestSupport.
- App : adaptateur `TelemetryDeckAnalytics` (SDK officiel copié dans `Packages/ThirdParty/TelemetryDeck`, plateformes relevées) ; événements : `app_launched`, `workout_started`, `workout_finished`, `photo_import_opened`, `photo_import_confirmed`.
- Identifiant d'app TelemetryDeck (public) dans `Config/*.xcconfig`.
- `Resources/PrivacyInfo.xcprivacy` : pas de suivi publicitaire ; données déclarées : photos (fonctionnement de l'app, non liées à l'identité), interactions avec le produit (analytics, non liées) ; raison d'usage de UserDefaults (CA92.1).

## À faire / à vérifier
- Versions du SDK : figées par Xcode dans le fichier `Package.resolved` du workspace (à commiter si GitHub Desktop le propose).
- Vérifier le SDK TelemetryDeck (version, signatures `initialize` / `signal`) : écrit de mémoire, la doc n'était pas accessible.
- Valider avec la politique de confidentialité si un consentement analytics est nécessaire (TelemetryDeck se présente comme anonyme) ; le type `analytics` existe déjà dans la table `consents`.
- Compléter le manifeste quand la FC (santé et forme) et la sync (identifiant utilisateur) arrivent.

## Critère de fin
- [ ] Au lancement et au début / fin d'une séance, les événements apparaissent dans le tableau de bord TelemetryDeck (quelques minutes de délai).
