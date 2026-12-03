# T-029 — Course : distance et vitesse réelles pendant le bloc

- **Statut** : en cours (code écrit sur la branche, pas encore poussé ; à tester dehors)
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

## État du code
- Domain : `LocationSample`, `DistanceTracker` (haversine, filtre précision > 30 m et sauts > 12 m/s, vitesse lissée sur 10 s), `LocationSource`, `PaceFormat`.
- Platform : `CoreLocationSource` ; TestSupport : `FakeLocationSource`.
- `RunViewModel` : distance / cible / réel pour les blocs de distance ; remise à zéro à chaque bloc ; GPS démarré seulement si la séance a des blocs de distance.
- Info.plist : `NSLocationWhenInUseUsageDescription`.
- Pas encore fait : indication d'écart (trop lent / trop rapide), version montre (T-030), swift test non lancé (Linux).
