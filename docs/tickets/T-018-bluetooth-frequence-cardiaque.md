# T-018 — Bluetooth : fréquence cardiaque

- **Statut** : en cours (code écrit, non compilé ; à tester sur l'iPhone avec la Vivoactive 5)
- **Priorité** : P1
- **Type** : feat
- **Dépend de** : T-017

## Pourquoi
Enregistrer la FC pendant la séance (capteur de poitrine ou montre qui diffuse la FC) et l'afficher dans le récap, sans passer par l'app Garmin.

## À faire
- Domain : protocole `HeartRateSource` (flux de `HRSample`), fake dans TestSupport.
- Platform : implémentation CoreBluetooth du service standard « Heart Rate » (0x180D) ; recherche, appairage, reconnexion ; `NSBluetoothAlwaysUsageDescription`.
- UI : choix de l'appareil avant le départ, FC affichée pendant la séance, courbe et zones dans le récap : **sur toute la séance et par bloc / set en tapant dessus** (Figma « Session Summary — HR », nœud 36:2 ; capture de référence : `docs/design/reference/every-x/05-recap-failure-et-frequence-cardiaque.jpg`).

## Contraintes
- Pas de Bluetooth dans le simulateur : test sur l'iPhone, avec un capteur ou une montre (Garmin : option « Diffuser la FC »).

## Critère de fin (sur l'iPhone)
- [ ] La FC du capteur s'affiche en direct et est enregistrée dans l'historique.

## Fait (01/12/2026)
- Domain : `HRSample`, `HeartRateSource`, `HeartRateParser` (service standard 0x180D / mesure 0x2A37), `HeartRateStats` (moyenne / min / max, par set) ; `SessionRecord.hrSamples` (les anciennes sessions sans FC restent lisibles : décodage tolérant, testé).
- Platform : `BluetoothHeartRateMonitor` (CoreBluetooth : recherche, connexion, reconnexion automatique).
- Écrans : ligne « Fréquence cardiaque » sur l'écran de départ (liste des capteurs), « ♥ bpm » pendant la séance, courbe de FC dans le récap avec **détail par set en touchant un set**.
- Une mesure par seconde enregistrée dans la session.

## Test sur l'iPhone
1. Vivoactive 5 : activer la diffusion de la FC (réglages capteurs de la montre : « Diffuser la FC », nom exact à vérifier).
2. Écran de départ d'une séance Every X : « ♥ Fréquence cardiaque » → choisir la montre.
3. Lancer la séance : « ♥ 1xx » en haut ; au récap, la courbe et les détails par set.
- [ ] Mesures reçues et affichées ; [ ] courbe dans le récap ; [ ] FC par set en touchant un set ; [ ] reconnexion après perte de signal.
