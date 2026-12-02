# T-025 — Retours terrain n°1 (PM5 réel, séance Every X)

Statut : code écrit, à valider sur l'iPhone par Dams. Suite de T-019.

## Validé en conditions réelles (ne pas toucher)
- Connexion au rameur et affichage des calories.
- Fin du set automatique quand les calories de l'étape sont atteintes.

## Demandes de Dams
1. **Grossir les infos pendant l'effort** (calories, nombre de burpees…) : titre de l'étape 52 pt, données du rameur 44 pt avec libellé.
2. **Remettre le rameur à zéro depuis l'app** : bouton dans la fenêtre du rameur, trame CSAFE `RESET` (0xF1 0x81 0x81 0xF2) écrite dans la caractéristique Receive 0x0021 du service de contrôle 0x0020. ⚠️ Non testé sur un PM5 : à valider (si le PM5 refuse, voir si `GOIDLE` 0x82 / `GOREADY` 0x87 est requis).
3. **Page résultats** : temps total de travail, carte fréquence cardiaque toujours présente (vide si pas de capteur), carte « Par mouvement » (rameur : temps, calories, distance, allure moyenne, watts moyens ; burpees : total de reps et temps passé). Même contenu dans « Copier le résultat ».

## Critère de fin (iPhone)
- Pendant un set : le titre de l'étape et les données du rameur se lisent facilement à bout de bras.
- Fenêtre « Rameur Concept2 » connectée : « Remettre le rameur à zéro » remet les compteurs du PM5 à zéro.
- Fin de séance : les trois blocs (temps de travail, FC, par mouvement) apparaissent, y compris sans capteur de FC.
