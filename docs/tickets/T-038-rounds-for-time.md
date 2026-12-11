# T-038 — Rounds répétés dans un For Time (« ×10 [A, B, C] »)

Origine : WOD « BURN FAT – You go, I go » : l'import mettait « x10 rounds » en simple note.

- Modèle : `Step.repeatCount` ; des étapes consécutives de même `repeatCount` forment un groupe répété N fois (`Workout.expandedSteps`).
- Séance : un tap par étape, « ROUND 3 / 10 » à l'écran, départ / arrivée hors groupe ; un bloc d'historique par round.
- Import : champ `repeat_count` (edge function v11, exemple 7).
- Affichage : « 10 ROUNDS » une seule fois dans l'en-tête de la fiche (pas de ×10 sur chaque ligne).
- Mode binôme : activé seulement si « You go, I go » est écrit (nom ou titre de partie) → `Workout.partnerMode`. L'écran affiche « ROUND 3 / 10 · À TOI 2/5 » / « PARTENAIRE 2/5 » (rounds impairs = toi).
- Annuler le dernier tap : bouton ↩︎ à gauche du bouton principal (For Time à rounds et AMRAP multi-exos) ; le bloc d'historique est ré-ouvert, pas dupliqué.
- Modifier à la main : menu ··· de la fiche → « Modifier la séance » (exercices, valeurs, rounds du groupe, sets, time cap, ajout / suppression). Les niveaux RX/Inter sont retirés après modification.
- Hors périmètre (reporté) : départs fixes des blocs (0:00 / 12:30 / 25:00), score au time cap.

Critère (iPhone) : réimporter la photo Burn Fat (nom avec « You go, I go ») → « ROUND r / 10 · À TOI / PARTENAIRE », ↩︎ revient d'une étape, « Modifier la séance » corrige une valeur ou le nombre de rounds. Avant : réimporter la photo Burn Fat → fiche « ×10 », séance : tap par étape, « ROUND r / 10 », arrivée → résumé.
Statut : code + tests écrits, à valider par Dams.
