# Roadmap

> Mise à jour par `/handoff`. Une étape = un critère de fin vérifiable sur l'iPhone.

## Plateformes
| Phase | Plateforme | Statut |
|---|---|---|
| 1 | iPhone (Expo) | 🟢 actif |
| 2 | Apple Watch via WorkoutKit (Development Build Codemagic, pas besoin de Mac) | ⏳ — nécessite une Apple Watch d'occasion (Series 4+ ou SE) pour tester |
| 3 | Garmin Connect IQ (Vivoactive 5) | 🟡 commencé en avance — voir `docs/garmin.md` |

## App iPhone — étapes
| Étape | Contenu | Statut |
|---|---|---|
| 1 | Bootstrap, onglets, design system | ✅ |
| 2-3 | Formats de séance (For Time, AMRAP, Intervals), exécution | ✅ |
| 4 | Corrections AMRAP/Intervals, Home, Profile, mode gym | ✅ |
| 5 | Polish, audio (`expo-audio`), haptics, stabilité | ✅ (à revalider, voir ci-dessous) |
| 6 | Import par photo (Claude Vision), vitesse GPS, records perso, analytics avec splits par round | ✅ |
| 7 | Refonte Liquid Glass (dégradé, cartes verre, Manrope) | ✅ partiel — tokens non centralisés (T-003) |
| 8 | Development Build iOS via Codemagic | 🟡 config commitée, bloqué jusqu'ici par l'activation du compte Apple Developer (pris en oct. 2026) |
| 9 | Intégration Garmin côté iPhone (module natif) | ⏳ dépend de l'étape 8 |
| 10 | Interval score partageable | ⏳ |
| 11 | Backend + communauté | ⏳ |

## App native (Swift) — plan vers la bêta (30/11/2026)
> Source : `docs/architecture.md`. L'app Expo reste la référence jusqu'à la parité.
| Lot | Contenu | Statut |
|---|---|---|
| A | Squelette, Domain, TimerEngine, écran de séance, bips/haptics, import photo, parcours Every X, sauvegarde locale + historique (T-010 à T-017) | ✅ testé simulateur ; installé sur iPhone (test) |
| B | Polish du parcours : page de synthèse avant départ, retours du test iPhone | ⏳ liste de Dams à recueillir |
| C | Cœur de la bêta (**compte Apple Developer non pris au 30/11/2026**, T-020) : serveur d'import IA (clé hors de l'app, T-002/T-014 option B), consentement IA, politique de confidentialité, TestFlight (CD Codemagic sur tag) | ⏳ bloque toute distribution |
| D | Bluetooth : fréquence cardiaque (T-018), puis ergomètres Concept2 / FTMS (T-019) | ⏳ |
| E | App Garmin : état du code à vérifier, lien iPhone ↔ montre (T-015), publication Connect IQ | ⏳ après la bêta 1 |

Ordre recommandé : B → D → C → bêta 1 (sans l'app Garmin) → E → bêta 2 (avec Garmin).

## Non-régression à revalider sur l'iPhone (ex-critères étape 5)
- [ ] Bip audio audible à 10 s de la fin (du bloc pour Intervals, du cap pour AMRAP), musique non coupée
- [ ] Haptics perceptibles à 10 s de la fin
- [ ] AMRAP : arrêt automatique au cap → écran résumé avec le nombre de rounds
- [ ] Intervals : passage auto au bloc suivant + bouton Skip
- [ ] Mode gym : badge « Round X/N » dans l'en-tête
- [ ] For Time et navigation entre séances sans régression

## Décisions en attente
- Définition exacte du premium (voir tension dans `docs/product.md`).
- Une seule famille de polices pour les chiffres (T-003).
- Proxy pour la clé API avant toute distribution externe, même TestFlight (T-002).

## Idées notées (à reprendre plus tard)
- Skill **Taste Skill** (https://www.tasteskill.dev/docs, plugin Claude Code `Leonxlnx/taste-skill`) : design de sites web. Utile pour le site anotherinterval.app et la page de politique de confidentialité, pas pour l'app SwiftUI. Installation : `/plugin marketplace add Leonxlnx/taste-skill` puis `/plugin install taste-skill@taste-skill`. Décision de Dams : plus tard.
