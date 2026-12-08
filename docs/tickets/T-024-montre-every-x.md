# T-024 — Montre Garmin : mode Every X (protocole v2)

Statut : code watch écrit, non compilé. Suite de T-015.

## Fait
- Vue Every X (série, chrono, étape, 3 métriques erg + FC) et gestes (`step_done`, `undo`, `pause`) dans `watch-garmin/`.
- Protocole v2 documenté dans `watch-garmin/README.md`.

## À faire
- Dams : compiler pour vivoactive5 (VS Code, Monkey C) et toucher l'écran d'attente dans le simulateur (mode démo).
- Package Swift `WearableGarmin` (Connect IQ Mobile SDK) : envoi de l'état, réception des actions.

## Critère de fin
Sur la montre, voir série/étape/chrono/cal/FC pendant une séance Every X et valider une étape d'un tap, avec l'iPhone qui avance.

## Décisions (Dams)
- Double tap pour valider l'étape (évite les erreurs de touche) ; à revoir après la beta avec les testeurs.
- Pas de « passer le set » sur la montre : le tap final de l'étape fait déjà passer au repos, comme sur l'iPhone.
- Plus tard : changement de mouvement détecté par l'accéléromètre de la montre, sans tap.
