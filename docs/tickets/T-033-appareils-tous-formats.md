# T-033 — Appareils (FC, rameur, montre) pour tous les formats

- **Statut** : en cours (FC faite sur la branche, à tester ; rameur et montre à faire)
- **Priorité** : P1
- **Type** : feat
- **Dépend de** : T-029

## Pourquoi
Les modules FC / Garmin / Concept2 doivent être le standard de **tous** les workouts (décision de Dams), pas seulement des Every X.

## À faire
- [x] FC : une mesure par seconde pendant le chrono, pour AMRAP / For Time / fractionné / séances en plusieurs parties (une seule courbe, parties décalées dans le temps).
- [x] FC en direct (♥ bpm) dans la barre du haut de l'écran de séance.
- [x] Courbe FC dans le détail d'une séance de l'historique (emplacement réservé sans capteur).
- [ ] Rameur : validation automatique des blocs en calories + mesures affichées (aujourd'hui Every X seulement).
- [ ] Montre Garmin : état de séance envoyé à la montre (dépend de l'app Garmin, T-030).
- [ ] Connexion des appareils dans les Réglages (une seule fois) plutôt que sur chaque écran avant départ.
- Tests : `HeartRateRunTests` (échantillonnage, sans capteur, fusion multi-parties).

## Critère de fin (iPhone)
- [ ] Avec une montre / ceinture connectée sur l'écran avant départ, un AMRAP ou un fractionné affiche ♥ en direct et la courbe FC dans l'historique.
