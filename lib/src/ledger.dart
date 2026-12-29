import 'dart:math' as math;

import 'models.dart';
import 'taxonomy.dart';

/// Mutable per-facet behavioral counters tracked strictly on device.
final class FacetLedgerEntry {
  FacetLedgerEntry({
    this.impressions = 0,
    this.clicks = 0,
    this.conversions = 0,
    this.dismissals = 0,
    this.unclickedStreak = 0,
    this.shortImpulse = 0,
    this.longImpulse = 0,
    this.firstSeenMs = 0,
    this.lastExposedMs = 0,
    this.lastEngagedMs = 0,
    this.wasCooled = false,
    this.override = FacetOverride.normal,
  });

  int impressions;
  int clicks;
  int conversions;
  int dismissals;
  double unclickedStreak;
  double shortImpulse;
  double longImpulse;
  int firstSeenMs;
  int lastExposedMs;
  int lastEngagedMs;
  bool wasCooled;
  FacetOverride override;

  /// Advances dual-memory EWMA impulses and rest-cooled streak to [nowMs].
  void advanceTo(int nowMs) {
    final anchor = math.max(lastExposedMs, lastEngagedMs);
    if (anchor <= 0 || nowMs <= anchor) return;
    final days = (nowMs - anchor) / Duration.millisecondsPerDay;
    if (!days.isFinite || days <= 0) return;
    shortImpulse *= math.pow(0.5, days / TasteLedger.shortHalfLifeDays);
    longImpulse *= math.pow(0.5, days / TasteLedger.longHalfLifeDays);
    if (days >= TasteLedger.streakDecayDays) {
      unclickedStreak *= math.pow(0.5, days / TasteLedger.streakDecayDays);
      if (unclickedStreak < 0.05) unclickedStreak = 0;
    }
    if (longImpulse >= 0.85 &&
        shortImpulse < 0.18 * longImpulse &&
        lastEngagedMs > 0 &&
        (nowMs - lastEngagedMs) >= const Duration(days: 40).inMilliseconds) {
      wasCooled = true;
    }
  }

  /// Creates a decayed copy without mutating the stored entry.
  FacetLedgerEntry decayedAt(int nowMs) {
    final copy = FacetLedgerEntry(
      impressions: impressions,
      clicks: clicks,
      conversions: conversions,
      dismissals: dismissals,
      unclickedStreak: unclickedStreak,
      shortImpulse: shortImpulse,
      longImpulse: longImpulse,
      firstSeenMs: firstSeenMs,
      lastExposedMs: lastExposedMs,
      lastEngagedMs: lastEngagedMs,
      wasCooled: wasCooled,
      override: override,
    );
    copy.advanceTo(nowMs);
    return copy;
  }

  Map<String, Object> toJson() => {
    'i': impressions,
    'c': clicks,
    'v': conversions,
    'd': dismissals,
    'u': double.parse(unclickedStreak.toStringAsFixed(3)),
    's': double.parse(shortImpulse.toStringAsFixed(4)),
    'l': double.parse(longImpulse.toStringAsFixed(4)),
    'fs': firstSeenMs,
    'le': lastExposedMs,
    'lg': lastEngagedMs,
    'wc': wasCooled,
    if (override != FacetOverride.normal) 'o': override.name,
  };

  static FacetLedgerEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    int readInt(Object? v) {
      if (v is int && v >= 0) return v;
      if (v is num && v.isFinite && v >= 0) return v.round();
      return 0;
    }

    double readDouble(Object? v, {double min = -20.0, double max = 20.0}) {
      if (v is num && v.isFinite) return v.toDouble().clamp(min, max);
      return 0;
    }

    return FacetLedgerEntry(
      impressions: readInt(raw['i']),
      clicks: readInt(raw['c']),
      conversions: readInt(raw['v']),
      dismissals: readInt(raw['d']),
      unclickedStreak: readDouble(raw['u'], min: 0, max: 1000),
      shortImpulse: readDouble(raw['s']),
      longImpulse: readDouble(raw['l']),
      firstSeenMs: readInt(raw['fs']),
      lastExposedMs: readInt(raw['le']),
      lastEngagedMs: readInt(raw['lg']),
      wasCooled: raw['wc'] == true,
      override: FacetOverride.fromName(raw['o']),
    );
  }
}

/// Pending click awaiting possible conversion into a bookmark or engaged watch.
final class AttributionRecord {
  AttributionRecord({
    required this.itemId,
    required this.clickedAtMs,
    required this.facets,
    this.driver,
    this.converted = false,
  });

  final String itemId;
  final int clickedAtMs;
  final Set<FacetKey> facets;
  final RecommendationComponent? driver;
  bool converted;

  Map<String, Object> toJson() => {
    'id': itemId,
    'at': clickedAtMs,
    'f': [for (final f in facets) f.storageKey],
    if (driver != null) 'd': driver!.name,
    if (converted) 'cv': true,
  };

  static AttributionRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final at = raw['at'];
    final fRaw = raw['f'];
    if (id is! String || id.isEmpty || id.length > 255) return null;
    if (at is! int || at <= 0) return null;
    final facets = <FacetKey>{};
    if (fRaw is List) {
      for (final item in fRaw.take(12)) {
        if (item is String) {
          final parsed = FacetKey.tryParse(item);
          if (parsed != null) facets.add(parsed);
        }
      }
    }
    RecommendationComponent? driver;
    final dRaw = raw['d'];
    if (dRaw is String) {
      for (final value in RecommendationComponent.values) {
        if (value.name == dRaw) {
          driver = value;
          break;
        }
      }
    }
    return AttributionRecord(
      itemId: id,
      clickedAtMs: at,
      facets: facets,
      driver: driver,
      converted: raw['cv'] == true,
    );
  }
}

/// Bounded, local-only behavioral ledger capturing exposures, clicks,
/// dismissals, click-to-conversion attribution, and user facet overrides.
class TasteLedger {
  TasteLedger();

  static const int maxFacets = 240;
  static const int maxAttributions = 120;
  static const double shortHalfLifeDays = 10.0;
  static const double longHalfLifeDays = 75.0;
  static const double streakDecayDays = 7.0;
  static const Duration attributionWindow = Duration(days: 14);

  final Map<FacetKey, FacetLedgerEntry> _facets = {};
  final Map<String, AttributionRecord> _attributions = {};
  final Map<RecommendationComponent, int> _componentConversions = {};

  Map<FacetKey, FacetLedgerEntry> get facets => Map.unmodifiable(_facets);
  Map<String, AttributionRecord> get attributions =>
      Map.unmodifiable(_attributions);
  Map<RecommendationComponent, int> get componentConversions =>
      Map.unmodifiable(_componentConversions);

  int activeAttributionCount(DateTime at) {
    final nowMs = at.millisecondsSinceEpoch;
    final cutoff = nowMs - attributionWindow.inMilliseconds;
    return _attributions.values
        .where((r) => !r.converted && r.clickedAtMs >= cutoff)
        .length;
  }

  FacetLedgerEntry _touch(FacetKey key, int nowMs) {
    final existing = _facets[key];
    if (existing != null) {
      existing.advanceTo(nowMs);
      return existing;
    }
    final created = FacetLedgerEntry(firstSeenMs: nowMs);
    _facets[key] = created;
    _pruneFacets();
    return created;
  }

  void _pruneFacets() {
    if (_facets.length <= maxFacets) return;
    final sorted = _facets.entries.toList()
      ..sort((a, b) {
        final ao = a.value.override != FacetOverride.normal ? 1 : 0;
        final bo = b.value.override != FacetOverride.normal ? 1 : 0;
        if (ao != bo) return bo.compareTo(ao);
        final aScore =
            a.value.conversions * 4 + a.value.clicks * 2 + a.value.impressions;
        final bScore =
            b.value.conversions * 4 + b.value.clicks * 2 + b.value.impressions;
        if (aScore != bScore) return bScore.compareTo(aScore);
        return math
            .max(b.value.lastEngagedMs, b.value.lastExposedMs)
            .compareTo(math.max(a.value.lastEngagedMs, a.value.lastExposedMs));
      });
    _facets
      ..clear()
      ..addEntries(sorted.take(maxFacets));
  }

  void _pruneAttributions(int nowMs) {
    final cutoff = nowMs - attributionWindow.inMilliseconds * 2;
    _attributions.removeWhere((_, r) => r.clickedAtMs < cutoff);
    if (_attributions.length <= maxAttributions) return;
    final sorted = _attributions.entries.toList()
      ..sort((a, b) => b.value.clickedAtMs.compareTo(a.value.clickedAtMs));
    _attributions
      ..clear()
      ..addEntries(sorted.take(maxAttributions));
  }

  /// Records newly visible recommendation impressions. Returns `true` when at
  /// least one facet counter changed.
  bool recordExposures(
    Iterable<RecommendCandidate> items, {
    required DateTime at,
    Set<String>? sessionSeen,
  }) {
    final nowMs = at.millisecondsSinceEpoch;
    var changed = false;
    for (final item in items) {
      if (item.id.isEmpty || item.facets.isEmpty) continue;
      if (sessionSeen != null && !sessionSeen.add(item.id)) continue;
      for (final facet in item.facets) {
        final entry = _touch(facet, nowMs);
        entry.impressions++;
        entry.unclickedStreak = (entry.unclickedStreak + 1).clamp(0, 1000);
        entry.lastExposedMs = math.max(entry.lastExposedMs, nowMs);
        changed = true;
      }
    }
    return changed;
  }

  /// Records a click on a recommended item and opens/refreshes an attribution
  /// window for subsequent bookmarking or engaged playback.
  void recordClick(
    RecommendCandidate item, {
    required DateTime at,
    RecommendationComponent? driver,
  }) {
    if (item.id.isEmpty) return;
    final nowMs = at.millisecondsSinceEpoch;
    final norm = item.facets.isEmpty
        ? 1.0
        : 1.0 / math.sqrt(item.facets.length);
    for (final facet in item.facets) {
      final entry = _touch(facet, nowMs);
      if (entry.unclickedStreak >= 6) entry.wasCooled = true;
      entry.clicks++;
      entry.unclickedStreak = 0;
      entry.shortImpulse = (entry.shortImpulse + 0.35 * norm).clamp(-20, 20);
      entry.longImpulse = (entry.longImpulse + 0.15 * norm).clamp(-20, 20);
      entry.lastEngagedMs = math.max(entry.lastEngagedMs, nowMs);
    }
    _attributions[item.id] = AttributionRecord(
      itemId: item.id,
      clickedAtMs: nowMs,
      facets: Set.of(item.facets),
      driver: driver,
    );
    _pruneAttributions(nowMs);
  }

  /// Records a positive watch or collection conversion. Returns `true` if it
  /// closed an active recommendation click attribution.
  bool recordConversion({
    required String itemId,
    Iterable<FacetKey> fallbackFacets = const [],
    double strength = 1.0,
    required DateTime at,
  }) {
    final nowMs = at.millisecondsSinceEpoch;
    final weight = strength.isFinite ? strength.clamp(0.1, 3.0) : 1.0;
    final record = _attributions[itemId];
    final cutoff = nowMs - attributionWindow.inMilliseconds;
    final attributed =
        record != null && !record.converted && record.clickedAtMs >= cutoff;
    final facets = <FacetKey>{...?record?.facets, ...fallbackFacets};
    final norm = facets.isEmpty ? 1.0 : 1.0 / math.sqrt(facets.length);
    for (final facet in facets) {
      final entry = _touch(facet, nowMs);
      if (entry.unclickedStreak >= 6) entry.wasCooled = true;
      if (attributed) entry.conversions++;
      entry.unclickedStreak = 0;
      entry.shortImpulse = (entry.shortImpulse + 0.9 * weight * norm).clamp(
        -20,
        20,
      );
      entry.longImpulse = (entry.longImpulse + 0.55 * weight * norm).clamp(
        -20,
        20,
      );
      entry.lastEngagedMs = math.max(entry.lastEngagedMs, nowMs);
    }
    if (attributed) {
      record.converted = true;
      final driver = record.driver;
      if (driver != null) {
        _componentConversions[driver] =
            (_componentConversions[driver] ?? 0) + 1;
      }
      return true;
    }
    return false;
  }

  /// Records an explicit "Not interested" dismissal ([hard] = true) or soft
  /// negative signal ([hard] = false).
  void recordDismissal({
    String? itemId,
    Iterable<FacetKey> facets = const [],
    required DateTime at,
    bool hard = true,
  }) {
    final nowMs = at.millisecondsSinceEpoch;
    final record = itemId == null ? null : _attributions.remove(itemId);
    final targets = <FacetKey>{...facets, ...?record?.facets};
    final norm = targets.isEmpty ? 1.0 : 1.0 / math.sqrt(targets.length);
    final penalty = hard ? 0.7 : 0.15;
    for (final facet in targets) {
      final entry = _touch(facet, nowMs);
      if (hard) entry.dismissals++;
      entry.unclickedStreak = (entry.unclickedStreak + (hard ? 2.0 : 0.5))
          .clamp(0, 1000);
      entry.shortImpulse = (entry.shortImpulse - penalty * norm).clamp(-20, 20);
      if (hard) {
        entry.longImpulse = (entry.longImpulse - 0.25 * norm).clamp(-20, 20);
      }
      entry.lastExposedMs = math.max(entry.lastExposedMs, nowMs);
    }
  }

  /// Applies a manual override (`normal`, `boost`, or `snooze`) to [facet].
  void setOverride(FacetKey facet, FacetOverride override, {DateTime? at}) {
    final nowMs = (at ?? DateTime.now()).millisecondsSinceEpoch;
    final entry = _touch(facet, nowMs);
    entry.override = override;
    if (override == FacetOverride.boost) {
      entry.unclickedStreak = 0;
    }
    if (override == FacetOverride.normal &&
        entry.impressions == 0 &&
        entry.clicks == 0 &&
        entry.conversions == 0 &&
        entry.dismissals == 0 &&
        entry.shortImpulse == 0 &&
        entry.longImpulse == 0) {
      _facets.remove(facet);
    }
  }

  /// Returns `true` when [facet] is currently boosted/seeded as a starter pick.
  bool isStarterSeeded(FacetKey facet) =>
      _facets[facet]?.override == FacetOverride.boost;

  /// Toggles a cold-start starter facet on or off with a gentle positive
  /// impulse so brand-new viewers immediately awaken their taste portrait.
  /// Returns `true` when the facet is seeded after the toggle.
  bool toggleStarterFacet(FacetKey facet, {DateTime? at}) {
    final nowMs = (at ?? DateTime.now()).millisecondsSinceEpoch;
    final entry = _touch(facet, nowMs);
    if (entry.override == FacetOverride.boost) {
      entry.override = FacetOverride.normal;
      if (entry.impressions == 0 &&
          entry.clicks == 0 &&
          entry.conversions == 0 &&
          entry.dismissals == 0) {
        entry.shortImpulse = 0;
        entry.longImpulse = 0;
        _facets.remove(facet);
      }
      return false;
    }
    entry.override = FacetOverride.boost;
    entry.shortImpulse = math.max(entry.shortImpulse, 0.65);
    entry.longImpulse = math.max(entry.longImpulse, 0.45);
    entry.lastEngagedMs = math.max(entry.lastEngagedMs, nowMs);
    entry.unclickedStreak = 0;
    return true;
  }

  /// Returns `true` when every facet in [preset] is currently boosted/seeded.
  bool isPresetActive(TastePreset preset) =>
      preset.facets.isNotEmpty && preset.facets.every(isStarterSeeded);

  /// Toggles a [TastePreset] bundle on or off in one tap. Returns `true` when
  /// the bundle is active after toggling.
  bool togglePreset(TastePreset preset, {DateTime? at}) {
    if (isPresetActive(preset)) {
      for (final facet in preset.facets) {
        if (isStarterSeeded(facet)) {
          toggleStarterFacet(facet, at: at);
        }
      }
      return false;
    }
    for (final facet in preset.facets) {
      if (!isStarterSeeded(facet)) {
        toggleStarterFacet(facet, at: at);
      }
    }
    return true;
  }

  /// Clears unclicked fatigue streaks (and optionally snooze overrides)
  /// without discarding click or conversion history.
  void relieveFatigue({bool unsnooze = false, DateTime? at}) {
    final nowMs = (at ?? DateTime.now()).millisecondsSinceEpoch;
    for (final entry in _facets.values) {
      entry.advanceTo(nowMs);
      entry.unclickedStreak = 0;
      if (unsnooze && entry.override == FacetOverride.snooze) {
        entry.override = FacetOverride.normal;
      }
    }
  }

  void clearOverrides() {
    for (final entry in _facets.values) {
      entry.override = FacetOverride.normal;
    }
  }

  void clear() {
    _facets.clear();
    _attributions.clear();
    _componentConversions.clear();
  }

  Map<String, Object> toJson() => {
    'v': 1,
    'f': {for (final e in _facets.entries) e.key.storageKey: e.value.toJson()},
    'a': [for (final r in _attributions.values) r.toJson()],
    'cc': {for (final e in _componentConversions.entries) e.key.name: e.value},
  };

  factory TasteLedger.fromJson(Object? raw) {
    final ledger = TasteLedger();
    if (raw is! Map) return ledger;
    final fRaw = raw['f'];
    if (fRaw is Map) {
      for (final pair in fRaw.entries) {
        if (ledger._facets.length >= maxFacets) break;
        if (pair.key is! String) continue;
        final key = FacetKey.tryParse(pair.key as String);
        final entry = FacetLedgerEntry.fromJson(pair.value);
        if (key != null && entry != null) {
          ledger._facets[key] = entry;
        }
      }
    }
    final aRaw = raw['a'];
    if (aRaw is List) {
      for (final item in aRaw.take(maxAttributions)) {
        final record = AttributionRecord.fromJson(item);
        if (record != null) {
          ledger._attributions[record.itemId] = record;
        }
      }
    }
    final ccRaw = raw['cc'];
    if (ccRaw is Map) {
      for (final component in RecommendationComponent.values) {
        final count = ccRaw[component.name];
        if (count is int && count > 0) {
          ledger._componentConversions[component] = count;
        }
      }
    }
    return ledger;
  }
}
