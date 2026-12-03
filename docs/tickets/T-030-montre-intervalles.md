# T-030 — Montre Garmin : intervalles de course, installation sur la Vivoactive 5

- **Statut** : à faire
- **Priorité** : P1
- **Type** : feat
- **Dépend de** : T-024 (Every X sur montre), T-027

## Pourquoi
Les séances de course sont suivies sur la montre : la montre doit afficher bloc, allure cible/réelle, distance et repos, avec ses propres mesures GPS.

## À faire
- Protocole v3 : état de bloc de course (distance cible, allure cible, durée, repos), mesures remontées par la montre.
- Écran Monkey C dédié aux blocs de course (allure cible et réelle, distance, chrono, bloc suivant).
- **Installation sur la montre** : export `.iq`, dépôt sur le compte développeur Garmin (pas de port USB-A : voie Connect IQ Store). Identifiant de l'app déjà remplacé par un vrai UUID.
- Test de bout en bout avec la vraie Vivoactive 5.

## Critère de fin (iPhone + montre)
- [ ] L'app est installée sur la montre.
- [ ] Une séance à intervalles de course lancée sur l'iPhone s'affiche et se pilote sur la montre.
