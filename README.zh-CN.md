# shiori-recommend

[Shiori](https://github.com/SXP-Simon/shiori) 的纯 Dart 组成成分式番剧推荐引擎与本机立体口味画像模块。

[English](README.md)

## 设计原则

- **零运行时依赖**：仅依赖 Dart SDK（`^3.10.0`），不包含 Flutter、`dart:io`、网络或持久化实现。
- **单一公开入口**：宿主只通过 `package:shiori_recommend/shiori_recommend.dart` 引用公开接口。
- **纯本机演化**：曝光、点击、忽略以及点击→追番/有效观看的归因转化完全保留在调用方持久化的 `TasteLedger` 中。
- **有生命力的推荐**：基于双时间窗记忆演化五个生命周期阶段（萌芽 / 升温 / 常青 / 冷却 / 回暖），计算平滑点击率与转化率，提供四种风味配方（均衡生长 / 舒适区 / 破圈探索 / 回暖拾遗）及单卡片成分拆解。

## 检查命令

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
```
