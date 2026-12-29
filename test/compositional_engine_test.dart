import 'dart:math' as math;

import 'package:shiori_recommend/shiori_recommend.dart';
import 'package:test/test.dart';

void main() {
  const sciFi = FacetKey(FacetKind.genre, '科幻');
  const slice = FacetKey(FacetKind.genre, '日常');
  const healing = FacetKey(FacetKind.mood, '治愈');
  const mystery = FacetKey(FacetKind.genre, '悬疑');

  test('flavors shift rankings and score breakdowns sum to 1.0', () {
    final now = DateTime.utc(2026, 6, 1);
    final profile = TasteSeedProfile()
      ..recordItem(
        id: 'fav1',
        titles: const ['Core Sci-Fi'],
        facets: {sciFi},
        weight: 3.0,
        updatedAt: now.subtract(const Duration(days: 35)),
        now: now,
      );
    final ledger = TasteLedger();
    for (var i = 0; i < 4; i++) {
      ledger.recordExposures([
        RecommendCandidate(id: 'sci-$i', facets: {sciFi}),
      ], at: now.subtract(const Duration(days: 1)));
    }

    final pool = [
      RecommendCandidate(
        id: 'familiar',
        titles: const ['Star Fleet'],
        facets: {sciFi},
        quality: 0.72,
        trend: 0.65,
      ),
      RecommendCandidate(
        id: 'fresh',
        titles: const ['Silent Garden'],
        facets: {mystery, healing},
        quality: 0.75,
        trend: 0.55,
        seasonal: true,
      ),
      RecommendCandidate(
        id: 'seq',
        titles: const ['Star Fleet Season 2'],
        facets: {sciFi},
        quality: 0.10,
        trend: 0.05,
      ),
    ];

    final comfort = RecommendationEngine.rankBatch(
      pool,
      profile,
      math.Random(7),
      ledger: ledger,
      flavor: RecommendationFlavor.comfort,
      now: now,
      limit: 3,
    );
    final discovery = RecommendationEngine.rankBatch(
      pool,
      profile,
      math.Random(7),
      ledger: ledger,
      flavor: RecommendationFlavor.discovery,
      now: now,
      limit: 3,
    );

    expect(comfort.first.candidate.id, 'familiar');
    expect(discovery.first.candidate.id, 'fresh');

    for (final pick in [...comfort, ...discovery]) {
      final sum = pick.breakdown.shares.values.fold(0.0, (a, b) => a + b);
      expect(sum, closeTo(1.0, 0.0001));
    }

    // Known title and excluded ID never appear.
    final filtered = RecommendationEngine.rankBatch(
      pool,
      profile,
      math.Random(7),
      exclude: const {'fresh'},
      now: now,
      limit: 3,
    );
    expect(filtered.any((p) => p.candidate.id == 'fresh'), isFalse);

    final portrait = RecommendationEngine.buildPortrait(
      profile: profile,
      ledger: ledger,
      flavor: RecommendationFlavor.balanced,
      now: now,
      sampleBreakdowns: comfort.map((p) => p.breakdown),
    );
    expect(portrait.totalImpressions, 4);
    expect(portrait.byStage[FacetLifecycleStage.core], isNotEmpty);
  });

  test('boost and snooze overrides immediately reshape candidate scores', () {
    final now = DateTime.utc(2026, 6, 1);
    final profile = TasteSeedProfile();
    final ledger = TasteLedger()
      ..setOverride(slice, FacetOverride.boost, at: now)
      ..setOverride(sciFi, FacetOverride.snooze, at: now);
    final picks = RecommendationEngine.rankBatch(
      [
        RecommendCandidate(id: 'a', facets: {sciFi}, quality: 0.7, trend: 0.7),
        RecommendCandidate(id: 'b', facets: {slice}, quality: 0.7, trend: 0.7),
      ],
      profile,
      math.Random(1),
      ledger: ledger,
      now: now,
      limit: 2,
    );
    expect(picks.first.candidate.id, 'b');
    expect(picks.first.breakdown.matchedFacets.first.facet, slice);
    expect(
      picks.last.breakdown.matchedFacets.first.stage,
      FacetLifecycleStage.cooling,
    );
  });
}
