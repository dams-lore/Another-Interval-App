# T-026 — Séances en plusieurs parties + « modèle » de WODs pour l'import photo

Statut : à faire (branche `claude/T-026-seances-en-parties`). Déclencheur : retour de Dams, tableau HYROX « You go, I go ».

## Problème
Photo : « AMRAP 15' (liste A) — REST 3' — AMRAP 15' (liste B) ». L'app a produit « Fractionné · 2 tours » avec une liste plate (repos 180 s au milieu, plus aucun chrono AMRAP). Cause : le modèle `Workout` n'a qu'un format + une liste plate de steps ; une séance composite ne peut pas être représentée. Ce n'est pas un défaut de lecture de l'IA.

## Périmètre
1. **Domain** : `Workout.parts: [WorkoutPart]` (format, capTime, rounds, intervalSeconds, steps, repos après la partie). Une séance simple = une seule partie ; rétrocompatible (décodage des anciennes séances, rien à migrer côté utilisateur).
2. **Edge Function `import-workout`** : le prompt demande un découpage en parties + exemples (few-shot). Réponse validée ; l'ancien format plat reste accepté.
3. **Mapper / DTO** (Backend, DataLayer) et écran de validation : afficher chaque partie avec son titre (« AMRAP 15 min », « Repos 3 min »).
4. **Lancement** : enchaîner les parties (AMRAP 1 → repos → AMRAP 2) avec un résumé final unique.
5. **« Modèle » de WODs** : jeu de cas de référence `docs/wod-corpus/` (photo + JSON attendu) qui sert à la fois d'exemples dans le prompt et de tests. Voir T-026 § Corpus.

## Corpus
- Chaque tableau qui rate = un cas ajouté (image + `expected.json`).
- Cas n°1 : HYROX You go, I go (2 × AMRAP 15', repos 3').
- Tests : le mapper et la validation sont testés sur les JSON attendus ; le prompt est évalué à la main sur les photos (pas d'appel IA en CI).

## Hors périmètre
Modernisation visuelle complète des écrans AMRAP / For time (ticket suivant) : ici on enchaîne les parties avec les écrans existants.

## Critère de fin (iPhone)
- Importer la photo HYROX : l'écran de validation montre 3 parties (AMRAP 15 min, Repos 3 min, AMRAP 15 min) avec les bons exercices.
- Lancer : le chrono 15:00 démarre, puis 3:00 de repos, puis le 2ᵉ AMRAP, puis un résumé unique.
- Une séance simple (ex. Every X) fonctionne comme avant.
