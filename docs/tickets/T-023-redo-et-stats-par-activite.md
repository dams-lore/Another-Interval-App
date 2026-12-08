# T-023 — Redo d'une session et stats compilées par activité

- **Statut** : en cours (Redo : code écrit, non compilé ; stats compilées : à faire)
- **Priorité** : P1
- **Type** : feat
- **Dépend de** : T-021

## Fait
- Depuis le détail d'une session passée (Activities → séance → session, ou « LAST SESSION » de la Home) : stats de la session et bouton **Redo** en bas.
- Redo relance la séance **telle qu'elle était** (copie figée de la session), passe par l'écran de départ (valeurs modifiables), et enregistre une **nouvelle session** à part. La séance enregistrée n'est pas modifiée par un Redo.

## À faire (plus tard)
- Stats compilées par activité refaite : évolution des temps, meilleur / moyenne par étape, régularité, records (données : `sessions` et `set_results`, voir `docs/data-plan.md`).
- Comparer une session à la précédente de la même activité.

## Critère de fin
- [ ] Redo lance la séance avec les valeurs de la session passée ; à la fin, une nouvelle ligne apparaît dans les sessions de l'activité ; la séance enregistrée garde ses valeurs.
