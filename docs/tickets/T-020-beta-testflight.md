# T-020 — Bêta 1 (TestFlight)

- **Statut** : bloqué (compte Apple Developer non pris : déclaré par Dams le 30/11/2026)
- **Priorité** : P0 pour la bêta
- **Type** : chore
- **Dépend de** : T-014 option B (serveur d'import)

## À faire
1. **Dams** : s'inscrire au programme Apple Developer (99 €/an) — décider l'éditeur : particulier (rapide, nom affiché = nom de Dams) ou société (numéro D-U-N-S, plus long ; changer d'éditeur plus tard demande un transfert d'app).
2. Serveur d'import (Supabase Edge Function) : la clé de l'IA quitte l'app ; quota et consentement.
3. Écran de consentement IA, politique de confidentialité (URL), privacy manifest.
4. Identifiant d'app (bundle ID) définitif, icône 1024 nette, splash.
5. Codemagic : build signé → TestFlight sur tag `v*`.
6. Testeurs internes (jusqu'à 100, sans relecture) puis externes (relecture Apple de la première version).
