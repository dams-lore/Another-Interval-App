# T-027 — Intervalles à cibles : intensité, repos calculé, groupes (moteur et modèle)

- **Statut** : à faire
- **Priorité** : P1
- **Type** : feat
- **Dépend de** : T-026 (séances en parties, mergé)

## Pourquoi
Les séances de course (seuil, VMA, 10 × 400 m…) ne tiennent pas dans le modèle actuel : l'intensité est un pourcentage d'une référence (« 95 % de la vitesse 15 km », « 90 % de la VMA »), le repos peut dépendre du temps de travail, et un set peut mêler deux intensités. Cas de référence (corpus `docs/wod-corpus/`, cas 02 et 03).

## Décisions de Dams (03/12/2026)
- Chaque bloc de course porte **distance ET durée**, et l'écran affiche la **vitesse cible et la vitesse réelle**.
- La **VMA** se calcule à partir du 5 km **ou** se saisit directement (test de piste).
- Au départ, le profil est vide : l'utilisateur renseigne ses records et les met à jour (voir T-028).
- Ces intervalles doivent aussi tourner **sur la montre** (T-030).

## À faire
- **Modèle (Domain)** : intensité d'un bloc = référence (`vma`, `allure15km`, `allure10km`, `allure5km`…) + pourcentage ; allure/vitesse cible calculées depuis le profil ; durée cible = distance × allure.
- **Règle de repos** par bloc : fixe, `= temps de travail × k` (mesuré), ou manuel.
- **Groupes** qui se répètent dans une partie (4 × (5 × 200 m)).
- **Moteur (TimerEngine)** : un repos « = temps de travail » se calcule d'après la durée réellement mise sur le bloc précédent.
- **Validation de cohérence** : signaler « ce set fait 900 m au lieu de 1000 m » (faute du tableau du cas 02, set 5).
- **Récapitulatif et import** : l'import (photo, voix) renvoie les pourcentages et références ; le mapper les convertit.
- Tests unitaires pour chaque règle (calcul d'allure, repos = travail, groupes, cohérence).

## Cas de référence (calculés avec 15 km en 1h25 → 5:40/km ; 5 km en 23 min → VMA ≈ 14,2 km/h)
- **Cas 02 « De Seuil 1 à Seuil 2 »** : 7 sets de 1000 m, repos 1 min en footing, 95 % allure 15 km = 5:58/km, 105 % = 5:24/km ; répartition 800/200, 700/300, 600/400, 500/500, 400/600 (le tableau porte 400/500 par erreur), 300/700, 200/800 ; durée totale ≈ 45:46.
- **Cas 03** : 5 × 5 min à 90 % de la VMA (12,8 km/h, 4:42/km, ≈ 1,07 km par bloc), repos 2 min ; durée totale 33 min.

## Livré dans ce ticket (moteur et import, vérifié par les tests)
- Modèle : `Intensity`, `RestRule`, `RunnerProfile` (VMA saisie ou estimée du 5 km), calcul d'allure/durée, `Step.intensity` / `Step.restRule`.
- Moteur : repos « = temps de travail × k » calculé sur le temps réellement mis ; bloc distance + intensité chronométré dès qu'un profil est connu.
- Groupes : `WorkoutPart.repeated(times:restBetween:)`.
- Import : l'IA renvoie `intensity_reference`, `intensity_percent`, `rest_factor` ; avertissement de cohérence sur l'écran de validation.

## Reste pour les autres tickets
- Affichage de l'allure cible dans l'écran de course et saisie du profil : T-028 (profil), T-029 (vitesse réelle).

## Critère de fin (iPhone)
- [ ] Importer une séance « 10 × 400 m, repos = temps de la course » : l'écran de validation affiche « Repos = temps de travail ».
- [ ] La séance lancée : le repos dure le temps réellement mis sur la course précédente.
- [ ] Importer le tableau « Seuil 1 → Seuil 2 » : l'avertissement signale le set 5 (900 m au lieu de 1000 m).
- [ ] Un repos « = temps de travail » dure bien le temps réellement mis sur la course précédente.
- [ ] Les séances existantes (AMRAP, Every X, parties) fonctionnent comme avant.

## Hors périmètre
Mesure réelle de la distance et de la vitesse (T-029), montre (T-030), écrans de création (T-031, T-032).
