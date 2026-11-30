# T-019 — Bluetooth : ergomètres Concept2 (RowErg, SkiErg, BikeErg) et machines FTMS

- **Statut** : à faire
- **Priorité** : P2
- **Type** : feat
- **Dépend de** : T-018

## Pourquoi
Récupérer calories, watts, allure et distance directement du moniteur PM5 (ce que fait ErgData) et valider automatiquement les étapes en calories (« 15 cal row »).

## À faire
- Domain : protocole `ErgDataSource`. Platform : Bluetooth du moniteur PM5 (services Concept2, doc « PM5 Bluetooth Smart Communication Interface ») ; machines tierces via le service standard « Fitness Machine » (FTMS, 0x1826).
- Validation automatique d'une étape en calories quand l'objectif est atteint.

## Contraintes
- Le PM5 n'accepte en général qu'une connexion : fermer ErgData pendant les tests.
- Doc à vérifier (Context7 indisponible dans la session du 30/11/2026).
- Test sur l'iPhone avec un vrai ergomètre.

## Critère de fin (sur l'iPhone)
- [ ] Les calories du PM5 s'affichent en direct et valident l'étape.
