import 'dart:math' as math;

import 'ledger.dart';
import 'taxonomy.dart';

/// Transient seed profile built from the host's current library, history, and
/// bookmarks. Never serialized or transmitted over the network.
class TasteSeedProfile {
  TasteSeedProfile({this.preferDub = false});

  final bool preferDub;
  final Set<String> knownIds = {};
  final Set<String> _knownTitles = {};
  final Map<String, double> _families = {};
  final Map<String, double> _terms = {};
  final Map<FacetKey, double> _longBase = {};
  final Map<FacetKey, double> _shortBase = {};
  final Map<FacetKey, int> _lastSeedMs = {};

  /// Records a known item (collection entry, watch history row, or bookmark).
  /// Pass [updatedAt] when known so recent engagement contributes to short-term
  /// momentum while older items anchor the long-term baseline.
  void recordItem({
    required String id,
    Iterable<String> titles = const [],
    Iterable<FacetKey> facets = const [],
    required double weight,
    DateTime? updatedAt,
    DateTime? now,
  }) {
    if (id.isNotEmpty) knownIds.add(id);
    final words = <String>{};
    for (final name in titles) {
      if (name.trim().isEmpty) continue;
      _knownTitles.add(AnimeTaxonomy.titleKey(name));
      if (weight == 0) continue;
      final family = AnimeTaxonomy.familyOf(name);
      _families[family] = (_families[family] ?? 0) + weight;
      words.addAll(AnimeTaxonomy.lexicalTerms(name));
    }
    if (weight == 0) return;
    for (final word in words) {
      _terms[word] = (_terms[word] ?? 0) + weight;
    }
    if (facets.isEmpty) return;
    final norm = 1.0 / math.sqrt(facets.length);
    final refNow = now ?? DateTime.now();
    final updatedMs = updatedAt?.millisecondsSinceEpoch ?? 0;
    final daysAgo = updatedAt == null
        ? 45.0
        : math.max(0.0, refNow.difference(updatedAt).inHours / 24.0);
    final shortFactor = math
        .pow(0.5, daysAgo / TasteLedger.shortHalfLifeDays)
        .toDouble();
    final longFactor = math
        .pow(0.5, daysAgo / TasteLedger.longHalfLifeDays)
        .toDouble();
    for (final key in facets) {
      _longBase[key] = (_longBase[key] ?? 0) + weight * norm * longFactor;
      _shortBase[key] = (_shortBase[key] ?? 0) + weight * norm * shortFactor;
      if (updatedMs > (_lastSeedMs[key] ?? 0)) _lastSeedMs[key] = updatedMs;
    }
  }

  /// Marks an item ID or title as already known/hidden without adding taste.
  void excludeId(String id) {
    if (id.isNotEmpty) knownIds.add(id);
  }

  bool isKnown({required String id, Iterable<String> titles = const []}) {
    if (id.isNotEmpty && knownIds.contains(id)) return true;
    for (final title in titles) {
      if (title.trim().isNotEmpty &&
          _knownTitles.contains(AnimeTaxonomy.titleKey(title))) {
        return true;
      }
    }
    return false;
  }

  Set<FacetKey> get allFacets => {..._longBase.keys, ..._shortBase.keys};

  double longBase(FacetKey key) => _longBase[key] ?? 0;
  double shortBase(FacetKey key) => _shortBase[key] ?? 0;
  int lastSeedMs(FacetKey key) => _lastSeedMs[key] ?? 0;
  double? familyScore(String family) => _families[family];

  double lexicalOverlap(Iterable<String> titles) {
    if (_terms.isEmpty) return 0;
    var overlap = 0.0;
    final seen = <String>{};
    for (final title in titles) {
      for (final word in AnimeTaxonomy.lexicalTerms(title)) {
        if (!seen.add(word)) continue;
        final w = _terms[word] ?? 0;
        overlap += w / (1 + w.abs());
      }
    }
    return (overlap * 0.22).clamp(-0.3, 0.3);
  }
}
