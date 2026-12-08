# T-034 — Design Liquid Glass sur toute l'app

**Statut** : en cours (branche `claude/T-034-liquid-glass`, empilée sur T-033)

Refonte visuelle de l'app native d'après l'artefact Design « Splash & Home — fond beige » (handoff `liquid-glass-handoff.md`, 07/12/2026).

## Fait
- Police **Manrope** (400/600/700/800) embarquée dans `DesignSystem` (`Font.ds(size, weight)`), licence OFL.
- Socle `LiquidGlass.swift` : fond beige `#F0EFEB` + halos radiaux, `glassCard`, `glassCTA`, `GlassIconButton`, `FormatChip`, `FloatingTabBar`.
- Écrans : Splash, Home, Activities, Profile (+ Running Records), Workout Detail, Import photo (3 états), Récap de fin (générique + Every X).
- Récap : zones FC (Zone 1–5, seuils fixes, `HeartRateZones`), courbe avec aire dégradée, toucher un mouvement/bloc/set met la FC en avant.
- Barre d'onglets flottante (Home / Activities / Profile).

## Pas touché (volontairement)
- Écran de séance vert (mode gym), compte à rebours rose, écrans Every X pendant l'effort.
- Écran avant départ (pas dans les artboards).

## Reste / à décider
- Onglet **Analytics** : pas d'écran dans l'app native, non créé.
- Choix du format (« New Workout — Format ») : dépend de T-031 (création manuelle).
- Share sheet / Story 9:16 : pas de fonctionnalité correspondante, à planifier.
- FC max personnelle pour des zones adaptées (aujourd'hui : seuils fixes 130 / 145 / 158 / 170).

## Critère de fin (iPhone)
Chaque écran listé ressemble à l'artboard (fond beige, halos violets, cartes en verre, Manrope), sans régression de comportement.
