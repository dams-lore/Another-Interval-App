# T-038 — Rounds répétés dans un For Time (« ×10 [A, B, C] »)

Origine : WOD « BURN FAT – You go, I go » : l'import mettait « x10 rounds » en simple note.

- Modèle : `Step.repeatCount` ; des étapes consécutives de même `repeatCount` forment un groupe répété N fois (`Workout.expandedSteps`).
- Séance : un tap par étape, « ROUND 3 / 10 » à l'écran, départ / arrivée hors groupe ; un bloc d'historique par round.
- Import : champ `repeat_count` (edge function v11, exemple 7).
- Hors périmètre (reporté) : départs fixes des blocs (0:00 / 12:30 / 25:00), mode binôme « You go, I go », score au time cap.

Critère (iPhone) : réimporter la photo Burn Fat → fiche « ×10 », séance : tap par étape, « ROUND r / 10 », arrivée → résumé.
Statut : code + tests écrits, à valider par Dams.
