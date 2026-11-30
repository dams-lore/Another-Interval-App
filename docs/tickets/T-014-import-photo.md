# T-014 — Import de séance par photo (killer feature)

- **Statut** : fait (option A validée sur l'iPhone par Dams le 26/11/2026 ; option B / T-002 avant toute distribution)
- **Priorité** : P0
- **Type** : feat
- **Dépend de** : T-011

## Pourquoi
Différenciateur n°1 du produit : photographier le tableau / la feuille du coach et obtenir une séance prête à lancer.

## Décision (21/11/2026, Dams)
- **Option A pour les tests** : appel direct à l'API Anthropic depuis l'app **Debug**, avec une clé de développement lue dans `apple/Apps/iOSApp/Config/Secrets.xcconfig` (ignoré par git, jamais en dur, jamais dans la version Release).
- **Option B avant toute distribution** : Edge Function Supabase `import-workout` (spec § 7) ; la clé ne doit jamais être dans l'app publiée. Voir T-002.

## Fichiers concernés
- `Backend` : `AnthropicImportClient`, `WorkoutImportDTO`. `DataLayer` : `WorkoutImportMapper`, `PhotoWorkoutImportService`.
- `Domain/WorkoutImportService`, `TestSupport/FakeWorkoutImportService`.
- `Features/FeaturePhotoImport` : `PhotoImportViewModel`, `PhotoImportView` (PhotosPicker, UI simple ; finition d'après Figma « Import 1/2/3 » plus tard).
- `apple/Apps/iOSApp` : bouton « Importer une séance par photo », config xcconfig.

## Retour du premier test (21/11/2026)
- Photo « EMF RX - DARK ZONE » (« Every 5:00 x 6 sets », 4 tâches : rameur en calories, burpees) refusée : « un fractionné demande au moins un bloc chronométré ».
- Corrigé : (1) format **Every X × N / EMOM** avec durée d'intervalle (`Workout.intervalSeconds`) et liste des tâches de l'intervalle ; (2) fractionné avec **blocs manuels** (reps, distance : bouton « Bloc terminé », chrono qui compte le temps du bloc) ; (3) prompt IA enrichi (calories, H/F 20/16, niveau RX, « Every X »).
- La séance est aussi dans la liste de démo (sans IA).

## Critère de fin
- [x] `swift test` vert (Backend, DataLayer, FeaturePhotoImport).
- [x] Dans le simulateur (photo glissée dans l'app Photos) : photo → séance affichée → « Lancer la séance » ouvre l'écran de séance avec les bons blocs.
- [x] Cas d'erreur lisibles : sans clé, photo illisible, hors ligne. (« sans clé » : tests unitaires ; les deux autres : iPhone.)

## Retour iPhone (26/11/2026, Dams)
- Photo → blocs de la séance corrects, « Lancer la séance » OK, erreurs lisibles (mode Avion, photo sans séance).

## Hors périmètre
- Caméra directe, consentement IA, quota gratuit, stockage de la séance (étapes suivantes).

## Option B : serveur d'import (30/11/2026)
- Fonction `import-workout` déployée sur Supabase (projet another-interval-dev) et **testée de bout en bout** avec la photo DARK ZONE : session anonyme -> refus sans consentement (403) -> consentement enregistré -> import réussi (format `emom`, 6 sets, intervalle 300 s, 4 étapes correctes) -> 3 imports acceptés puis refus au 4e (429, quota gratuit) -> l'utilisateur voit ses imports en lecture seule et ne peut pas en écrire (RLS).
- Coût observé : ~1 860 jetons en entrée et 250 à 350 en sortie par import.
- Reste : côté app, session anonyme + écran de consentement + appel de la fonction (à la place de l'appel direct avec la clé de dev, à retirer ensuite).

## Branchement de l'app sur le serveur (30/11/2026)
- Plus aucune clé d'IA dans l'app (le client Anthropic direct et `ANTHROPIC_API_KEY` sont supprimés).
- `Backend/SupabaseClient` : session anonyme (jetons dans le Trousseau iPhone), consentements, appel de `import-workout` ; reprise automatique si le jeton est refusé.
- Écran de consentement avant le premier import (« J'accepte » / « Non merci »), enregistré sur le serveur avec la version du texte.
- Messages clairs : consentement refusé, quota de 3 imports atteint, import désactivé, hors ligne.
- Adresse du serveur et clé publique dans `Config/Debug.xcconfig` et `Release.xcconfig` (avant la bêta : projet « prod » séparé).
- Critère de fin : [ ] import d'une photo depuis l'iPhone via le serveur ; [ ] 4e import refusé avec un message clair ; [ ] l'app ne contient plus de clé d'IA.
