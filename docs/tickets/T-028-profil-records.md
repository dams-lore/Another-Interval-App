# T-028 — Onglet Profil : records personnels

- **Statut** : code écrit, à valider sur l'iPhone
- **Priorité** : P1
- **Type** : feat
- **Dépend de** : maquette Figma, page « Profil » (fichier `akSiGekTw8lwC4Hr0UQJBp`) ; T-027 pour l'usage des records

## Pourquoi
Les intensités en pourcentage (T-027) ont besoin de références : temps sur 5 km, 10 km, 15 km, VMA, mais aussi max squat, deadlift, etc. pour les charges en pourcentage.

## Décisions de Dams
- Première version de test : un onglet **Profil** où l'utilisateur saisit ses records personnels (5 km, 10 km, max squat, max deadlift…). Il est **vide au départ** ; l'utilisateur le met à jour lui-même.
- La **VMA** se calcule depuis le 5 km (méthode : vitesse moyenne ÷ ~0,92 pour un effort de ~23 min, donné comme estimation) **ou** se saisit à la main.

## À faire
- Lire la page Profil dans Figma (T-028 démarre quand l'accès Figma fonctionne).
- Modèle `PersonalRecord` + dépôt (stockage local, pas de synchro tant que Backend 2 n'est pas fait).
- Calcul VMA depuis un temps de 5 km, saisie directe prioritaire sur le calcul.
- Les séances utilisent les records pour calculer allures et charges ; un record manquant s'affiche clairement (« renseigne ton 5 km »).
- Tests : calcul VMA, priorité saisie directe, mise à jour d'un record.

## Critère de fin (iPhone)
- [ ] L'onglet Profil existe, vide au premier lancement.
- [ ] Je saisis mon 5 km (23:00) : la VMA calculée apparaît (≈ 14,2 km/h) ; je peux la remplacer à la main.
- [ ] Une séance en % de VMA utilise ma valeur.

## Livré (03/12/2026)
- Onglet **Profile** copié de la maquette Figma (page « Profile », nœud 10:73), **sans emoji** : icônes système (figure.run, info.circle, chevron.right).
- Écran **Running Records** provisoire (pas de maquette) : VMA directe, 5 km, 10 km, 15 km ; la VMA est estimée du 5 km tant qu'aucune n'est saisie.
- Le profil alimente le lancement des séances (blocs distance + intensité chronométrés).
- Écarts avec la maquette : l'onglet Analytics n'existe pas encore (3 onglets : Home, Activities, Profile) ; le sous-titre de « Running Records » affiche les records saisis au lieu de « 1k · 5k · 10k · custom » ; Max squat, Max deadlift… viendront dans un second temps.
