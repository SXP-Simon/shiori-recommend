# Changelog

## 0.1.0

- Initial pure-Dart compositional anime recommendation engine with zero runtime dependencies.
- Canonical bilingual anime facet taxonomy across genre, setting, mood, origin, format, era, studio, and theme.
- Bounded on-device `TasteLedger` with dual-memory EWMA decay, exposure tracking, click-to-conversion attribution, fatigue cooling, and per-facet boost/snooze overrides.
- Five-stage facet lifecycle (`sprouting`, `rising`, `core`, `cooling`, `reviving`), Bayesian smoothed CTR/conversion rates, and four recommendation flavor presets (`balanced`, `comfort`, `discovery`, `revival`).
- MMR batch diversification with explainable `ScoreBreakdown` and `TastePortrait` snapshots.
