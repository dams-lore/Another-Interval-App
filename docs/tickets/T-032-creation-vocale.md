# T-032 — Création vocale d'une séance

- **Statut** : à faire
- **Priorité** : P2
- **Type** : feat
- **Dépend de** : T-027 (règles de repos)

## Pourquoi
Dicter sa séance (« 10 fois 400 mètres, repos égal au temps de course ») pour la générer.

## À faire
- Reconnaissance vocale iOS (Speech, français, sur l'appareil si possible) + autorisations micro / reconnaissance vocale.
- La fonction `import-workout` accepte du texte ; le prompt connaît « repos = temps de travail ».
- Mise à jour du consentement et du quota (le texte dicté part à l'IA).
- Écran de validation existant, avec correction ou redictée.

## Critère de fin (iPhone)
- [ ] Je dicte « 10 × 400 m, repos égal au temps de course » : la séance générée a 10 blocs de 400 m et un repos calculé.
