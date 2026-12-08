# Corpus de WODs (le « modèle » de l'import photo)

Chaque cas = une photo de tableau + le JSON que l'IA doit produire (`NN-nom.jpg` + `NN-nom.expected.json`).

- **Prompt** : les cas représentatifs sont copiés dans `EXAMPLES` de `supabase/functions/import-workout/index.ts`.
- **Tests** : les `expected.json` sont décodés et transformés par `WorkoutImportMapper` (voir `DataLayerTests`).
- **Règle** : chaque tableau qui rate à l'import devient un nouveau cas ici, puis on redéploie la fonction.

| N° | Cas | Particularité |
|----|-----|---------------|
| 01 | HYROX You go, I go | 2 × AMRAP 15' séparés par 3' de repos |
