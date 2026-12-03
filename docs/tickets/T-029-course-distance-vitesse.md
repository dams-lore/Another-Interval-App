# T-029 — Course : distance et vitesse réelles pendant le bloc

- **Statut** : à faire
- **Priorité** : P1
- **Type** : feat
- **Dépend de** : T-027

## Pourquoi
Dams veut voir, pendant un bloc de course, **la distance, la durée et la vitesse cible et réelle**.

## À faire
- Source de mesure : GPS de l'iPhone (CoreLocation, autorisation « pendant l'utilisation ») ; sur la montre, T-030 envoie ses propres mesures. En salle ou sur tapis : saisie manuelle ou source externe (hors périmètre).
- Écran de bloc : distance parcourue / distance cible, vitesse et allure réelles vs cibles.
- Indication d'écart (trop lent / trop rapide) sobre.
- Tests : calcul vitesse/allure à partir d'échantillons de position (service injecté).

## Critère de fin (iPhone)
- [ ] En courant dehors avec l'iPhone, la distance et la vitesse réelles évoluent et se comparent à la cible.
