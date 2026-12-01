# T-019 — Bluetooth : ergomètres Concept2 (RowErg, SkiErg, BikeErg) et machines FTMS

- **Statut** : en cours (code écrit, non compilé ; à tester avec un vrai PM5)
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

## Ce que dit la documentation Concept2 (lue le 01/12/2026)
- Le lien envoyé (`log.concept2.com/developers/documentation`) est l'**API du Logbook** (REST + OAuth2) : elle sert à **lire / écrire les résultats après coup** (ErgData les envoie au Logbook). Elle ne donne pas de données en direct. Elle demande une clé d'API Concept2 (portail développeur, contact ranking@concept2.com) ; pour un usage personnel, un jeton longue durée est générable depuis le profil du Logbook. Utile plus tard : importer les résultats d'un rameur dans l'historique.
- La **lecture en direct** vient de la spécification du moniteur PM5 (« Concept2 PM CSAFE Communication Definition », rév. 0.31, `cms.concept2.com`) : Bluetooth, base d'UUID `CE06XXXX-43E5-11E4-916C-0800200C9A66`, service Rowing `0x0030`, état général `0x0031`, additionnels `0x0032` et `0x0033` (calories totales, allure, FC).

## Fait
- Domain : `ErgReading`, `ErgSource`, `PM5Parser` (formats vérifiés dans la spécification, testés), source Bluetooth générique.
- Platform : `BluetoothErgMonitor` (recherche des moniteurs « PM5 », notifications 0x31 / 0x32 / 0x33).
- Every X : une étape en **calories** (« 12 cal Row ») est **validée toute seule** quand le rameur atteint l'objectif ; progression « 8 / 12 cal » affichée ; compteur du moniteur remis à zéro géré.

## À vérifier avec un vrai PM5
- [ ] Le moniteur apparaît dans la liste (nom « PM5 … ») et se connecte pendant qu'ErgData est fermé.
- [ ] Les calories avancent ; l'étape se valide à l'objectif.
- [ ] Reconnexion après perte de signal ; comportement si ErgData est ouvert en même temps.
