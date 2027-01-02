# shiori-recommend

Pure-Dart compositional anime recommendation engine and living on-device taste portrait for [Shiori](https://github.com/umbrae-lab/shiori).

[简体中文](README.zh-CN.md)

## Design Principles

- **Zero runtime dependencies**: Pure Dart SDK (`^3.10.0`). No Flutter, `dart:io`, network, or storage bindings.
- **Single public entry point**: Import `package:shiori_recommend/shiori_recommend.dart`.
- **On-device & privacy-first**: Exposure, click, dismissal, and watch/collection attribution stay strictly inside the caller's local `TasteLedger`.
- **Living lifecycle & explainable ingredients**: Tracks dual-memory momentum (`sprouting`, `rising`, `core`, `cooling`, `reviving`), smoothed CTR/conversion rates, flavor presets (`balanced`, `comfort`, `discovery`, `revival`), and per-card `ScoreBreakdown`.
- **Persona, guardrails & starter seeding**: Synthesizes a `TastePersona` archetype with Shannon-entropy diversity scoring, detects `coldStart` / `echoChamber` / `browsingFatigue` / `overFiltered` guardrails, penalizes unseen-franchise sequels, gates exploration slots by quality, and supports one-tap starter facet seeding and non-destructive fatigue relief.

## Checks

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
```
