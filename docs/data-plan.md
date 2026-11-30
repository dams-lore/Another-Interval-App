# Plan des données (backend Supabase)

> Proposition à valider par Dams (30/11/2026). Base : `docs/architecture.md` § 7–8, adaptée au code natif actuel (séances « Every X », splits, historique).
> Région UE (Francfort). Comptes de test en nom propre ; bascule « pro » après les premiers tests (rien de réel avant).

## Principes
- **Local-first** : l'app marche hors ligne ; le cloud synchronise (identifiants UUID créés dans l'app, « dernier écrit gagne » par `updated_at`, suppression logique `deleted_at`).
- **Minimum de données personnelles** : pas de photo conservée (elle n'existe que le temps de l'appel IA), pas de position GPS pour l'instant.
- **Sécurité par défaut** : RLS activée sur toutes les tables (`user_id = auth.uid()`), tests de requêtes croisées en CI. Aucune clé secrète dans l'app.
- **Suppression de compte** (exigée par Apple) : tout est supprimé en cascade + export des données (RGPD).

## Tables
| Table | Contenu | Remarques |
|---|---|---|
| `profiles` | nom affiché, unités, FC max / repos, créé / modifié | 1 ligne par compte ; compte anonyme au départ |
| `workouts` | id, nom, format, sport, `cap_time`, `rounds`, `interval_seconds`, source (manuel / photo), `steps` (JSON : type, mouvement, valeur, unité, poids, remarque) | les étapes restent en JSON : toujours lues avec la séance |
| `sessions` | id, `workout_id` (peut être supprimé), **copie figée de la séance** (JSON), début, durée, tours / sets finis, interval score (plus tard) | l'historique ne change pas si la séance est modifiée |
| `set_results` | session, n° de set, temps du set (vide = non fini), durée de l'intervalle, **splits par étape** (JSON : étape, mouvement, durée) | permet les stats set par set (meilleur / pire / écart) |
| `session_hr` | session, série de FC (JSON compact, 1 point / seconde) | une ligne par session ; seulement si un capteur est connecté |
| `personal_records` | mouvement, métrique, valeur, session, date | calculés par l'app, synchronisés |
| `entitlements` | premium oui / non, date de fin, source | **écrite seulement par le serveur** (webhook d'abonnement), lecture seule dans l'app |
| `ai_imports` | date, statut, modèle, jetons, coût | pour le quota gratuit et le suivi des coûts ; **aucune image** |
| `consents` | type (IA, analytics…), version, date | preuve du consentement avant l'envoi d'une photo à l'IA |
| `remote_config` | interrupteurs (ex. couper l'IA) | lecture publique, écriture admin |

Plus tard : `integrations` (jetons Strava / Garmin, chiffrés, jamais lisibles par l'app), `devices`.

## Stats
Calculées à partir de `sessions` et `set_results` (vues SQL) : moyenne, meilleur set, régularité, progression par mouvement, records. Pas de table séparée au début.

## Décisions (Dams, 30/11/2026)
1. **Courbe de FC par session** : oui ✅ — affichée sur toute la séance et **par bloc / set en tapant dessus** (maquette Figma « Session Summary — HR », nœud 36:2).
2. **GPS** : on n'enregistre pas la trace pour l'instant. ✅
3. **Comptes anonymes inactifs** : suppression après 12 mois. ✅ À repenser quand l'app est live : email de réactivation (impossible pour un compte anonyme : pas d'adresse, seulement pour les comptes créés avec Apple / email).
4. **Analytics** : TelemetryDeck (anonyme) pour la bêta. ✅ (recommandation de la spec technique, pas d'un tiers ; alternative plus complète mais plus intrusive : PostHog UE.)

## Ordre de mise en place
1. Projet Supabase `dev` + tables `profiles`, `ai_imports`, `consents`, `remote_config` + fonction `import-workout` (bêta 1).
2. Comptes (Sign in with Apple, email), puis `workouts` / `sessions` / `set_results` / `session_hr` + synchronisation (bêta 2).

## État du backend (30/11/2026)
- Projet **another-interval-dev** (organisation « AnotherIntervalApp », région eu-central-1, compte perso de Dams — à migrer vers le compte pro après la bêta). Réf. : `kxvwahwyvzialljddaes`, URL : `https://kxvwahwyvzialljddaes.supabase.co` (publique).
- Migration `supabase/migrations/20261130000001_bootstrap_beta1_tables.sql` appliquée : `profiles`, `ai_imports`, `consents`, `remote_config` (RLS sur toutes, aucune alerte de sécurité).
- Fonction `import-workout` déployée (jeton obligatoire). **À faire par Dams dans le tableau de bord** : (1) secret `ANTHROPIC_API_KEY` (clé dédiée au serveur), (2) activer « Allow anonymous sign-ins » (Authentication → Sign In / Providers).
- Reste côté app (T-014 option B) : session anonyme, écran de consentement, appel de la fonction à la place de l'appel direct.
