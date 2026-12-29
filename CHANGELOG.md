# Changelog

## 0.2.2

- Added `FacetKind.isTopical`, `FacetKey.matchesQuery`, `TastePortrait.topicalFacets`, `AnimeTaxonomy.facetsForKind`, and `AnimeTaxonomy.topicalCatalog`.
- Expanded canonical topical taxonomy to 85 anime tags across genre, setting, mood, and theme, plus Bangumi and AniList tag synonyms (`Iyashikei`, `CGDCT`, `Time Manipulation`, `Ensemble Cast`, `Space`, `芳文社`, `萝卜`, `智斗`, `轻改`, etc.).
- Restricted `TastePersona.primaryFacet` and `secondaryFacet` to topical facets so format, era, origin, and studio metadata (`TV`, `2025+`, etc.) never become headline taste labels.

## 0.2.1

- Added `TastePresetKind`, `TastePreset`, and five ready-to-use `AnimeTaxonomy.presets` bundles (`cozyEveryday`, `actionHype`, `mysteryTwists`, `sciFiFantasy`, `youthRomance`).
- Added `TasteLedger.isPresetActive`, `TasteLedger.togglePreset`, and `TastePortrait.activePresets`.
- Updated `TastePortrait.starterSeeds` to report every boosted facet in the ledger (including preset facets beyond `starterFacets`).

## 0.2.0

- Added `AnimeTaxonomy.starterFacets` for cold-start onboarding and `AnimeTaxonomy.isLikelySequel` for explicit sequel detection.
- Added unseen-franchise sequel penalty (`ScoreBreakdown.sequelPenalty`), quality-floored exploration weighting/slot gating, and adaptive anti-monotony relief in `RecommendationEngine`.
- Added `TasteArchetypeKind`, `TasteGuardrailKind`, `TastePersona`, and `TastePortrait.persona` / `activeGuardrails` / `starterSeeds` diagnostics.
- Added `TasteLedger.isStarterSeeded`, `toggleStarterFacet`, and non-destructive `relieveFatigue`.

## 0.1.0

- Initial pure-Dart compositional anime recommendation engine with zero runtime dependencies.
- Canonical bilingual anime facet taxonomy across genre, setting, mood, origin, format, era, studio, and theme.
- Bounded on-device `TasteLedger` with dual-memory EWMA decay, exposure tracking, click-to-conversion attribution, fatigue cooling, and per-facet boost/snooze overrides.
- Five-stage facet lifecycle (`sprouting`, `rising`, `core`, `cooling`, `reviving`), Bayesian smoothed CTR/conversion rates, and four recommendation flavor presets (`balanced`, `comfort`, `discovery`, `revival`).
- MMR batch diversification with explainable `ScoreBreakdown` and `TastePortrait` snapshots.
