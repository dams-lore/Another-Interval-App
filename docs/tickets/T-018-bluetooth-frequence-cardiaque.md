# T-018 — Bluetooth : fréquence cardiaque

- **Statut** : à faire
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
