# shiori-recommend

Pure-Dart compositional anime recommendation engine and living on-device taste portrait for [Shiori](https://github.com/SXP-Simon/shiori).

[简体中文](README.zh-CN.md)

## Design Principles

- **Zero runtime dependencies**: Pure Dart SDK (`^3.10.0`). No Flutter, `dart:io`, network, or storage bindings.
- **Single public entry point**: Import `package:shiori_recommend/shiori_recommend.dart`.
- **On-device & privacy-first**: Exposure, click, dismissal, and watch/collection attribution stay strictly inside the caller's local `TasteLedger`.
- **Living lifecycle & explainable ingredients**: Tracks dual-memory momentum (`sprouting`, `rising`, `core`, `cooling`, `reviving`), smoothed CTR/conversion rates, flavor presets (`balanced`, `comfort`, `discovery`, `revival`), and per-card `ScoreBreakdown`.

## Checks

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
```
