# T-035 — Every X progressif, sans limite de sets

**Origine** : séance « EMF RX – Dark Zone Burpees And Row – RETEST » (EMOM as long as possible, +2 cal / +2 burpees par set).
Problèmes constatés : l'import échouait (« Un EMOM demande un nombre de minutes positif. »), puis la séance retombait sur 1 seul intervalle.

## Modèle
- `Workout.rounds == nil` sur un EMOM = **jusqu'à l'échec** (`isOpenEnded`, plafond 30 sets). Plus d'erreur à la validation.
- `Step.startOffset` : fenêtre (burpees à 3:00 même si le row est fini avant → temps gagné = repos).
- `Step.progression` : + N par set réussi. `Step.alternateValue` : départ alternatif (42 / 30 cal), choisi avant le départ.
- Import (Edge Function v8 + DTO `start_seconds`, `progression`, `alt_value`).

## Course
- Étape pas encore ouverte : écran de repos « Burpees dans 0:42 » ; le gros bouton annule l'étape précédente.
- Set non fini à la fin de l'intervalle : séance en pause, écran rouge « Combien de … as-tu faites ? » → score exact (« 5 sets + 40 cal »)
  ou « J'avais fini, on continue ». Premier set raté = fin de séance.

## Critère de fin (iPhone)
1. Reprendre la photo du WOD → import OK, récap « EVERY 5:00 · JUSQU'À L'ÉCHEC », choix départ 42 / 30.
2. Lancer : row à 0:00, burpees dès 3:00, valeurs +2 au set suivant.
3. Laisser un set se terminer sans valider : question du score, puis récap avec le score exact.

Statut : code + tests écrits, **à valider par Dams** sur iPhone.

## Niveaux (RX / Inter + / Inter)
- `Workout.variants` (`WorkoutVariant` : label + format, blocs, cap, sets, intervalle, parties suivantes) et `variantIndex` ; les champs de la séance reprennent le niveau choisi.
- Import : l'IA renvoie `variants` quand le tableau propose plusieurs niveaux (Edge Function v9).
- Fiche de séance : sélecteur « Niveau » (chips) visible seulement s'il y a ≥ 2 niveaux ; la fiche et « Lancer la séance » suivent le niveau choisi.
- Critère : réimporter la photo « Chest to bar Vaccin » → 3 niveaux RX / Inter + / Inter, lancer Inter → 30 single under + 5 butterfly C2B.
- Import : juste après la lecture, écran « Quel niveau ? » avec un bouton par niveau (2 niveaux = 2 boutons, 3 = 3) et ses valeurs ; la séance s'ouvre sur le choix. Les puces de la fiche permettent de changer plus tard.
