import 'package:shiori_recommend/shiori_recommend.dart';
import 'package:test/test.dart';

void main() {
  const sciFi = FacetKey(FacetKind.genre, '科幻');
  const slice = FacetKey(FacetKind.genre, '日常');
  const healing = FacetKey(FacetKind.mood, '治愈');
  const mecha = FacetKey(FacetKind.genre, '机战');

  test('tracks exposure -> click -> conversion attribution once', () {
    final t0 = DateTime.utc(2026, 1, 1);
    final ledger = TasteLedger();
    final show = RecommendCandidate(id: 's1', facets: {sciFi, mecha});

    expect(
      ledger.recordExposures([show], at: t0, sessionSeen: <String>{}),
      isTrue,
    );
    final seen = <String>{};
    expect(ledger.recordExposures([show], at: t0, sessionSeen: seen), isTrue);
    expect(ledger.recordExposures([show], at: t0, sessionSeen: seen), isFalse);

    ledger.recordClick(
      show,
      at: t0.add(const Duration(hours: 2)),
      driver: RecommendationComponent.vitality,
    );
    expect(ledger.activeAttributionCount(t0.add(const Duration(days: 1))), 1);

    // First conversion within 14 days closes the attribution.
    expect(
      ledger.recordConversion(
        itemId: 's1',
        at: t0.add(const Duration(days: 2)),
      ),
      isTrue,
    );
    // Repeated watch updates do not double-count conversions.
    expect(
      ledger.recordConversion(
        itemId: 's1',
        at: t0.add(const Duration(days: 3)),
      ),
      isFalse,
    );
    expect(ledger.facets[sciFi]!.conversions, 1);
    expect(ledger.facets[sciFi]!.clicks, 1);
    expect(ledger.componentConversions[RecommendationComponent.vitality], 1);

    // Attribution outside 14-day window does not count as converted.
    final lateShow = RecommendCandidate(id: 's2', facets: {slice});
    ledger.recordClick(lateShow, at: t0);
    expect(
      ledger.recordConversion(
        itemId: 's2',
        at: t0.add(const Duration(days: 16)),
      ),
      isFalse,
    );
    expect(ledger.facets[slice]!.conversions, 0);
  });

  test(
    'evolves facets across sprouting, rising, core, cooling, and reviving',
    () {
      final t0 = DateTime.utc(2026, 1, 1);
      final ledger = TasteLedger();
      final profile = TasteSeedProfile();

      // Sprouting facet: light exposure, low long-term evidence.
      ledger.recordExposures([
        RecommendCandidate(id: 'new1', facets: {healing}),
      ], at: t0);
      var vit = RecommendationEngine.evaluateVitalities(
        profile: profile,
        ledger: ledger,
        now: t0,
      );
      expect(vit[healing]!.stage, FacetLifecycleStage.sprouting);

      // Rising facet: fresh strong engagement.
      ledger.recordConversion(
        itemId: 'r1',
        fallbackFacets: {sciFi},
        strength: 2.0,
        at: t0,
      );
      vit = RecommendationEngine.evaluateVitalities(
        profile: profile,
        ledger: ledger,
        now: t0,
      );
      expect(vit[sciFi]!.stage, FacetLifecycleStage.rising);

      // Core facet: substantial long-term seed without recent burst.
      profile.recordItem(
        id: 'core1',
        facets: {slice},
        weight: 3.0,
        updatedAt: t0.subtract(const Duration(days: 30)),
        now: t0,
      );
      const drama = FacetKey(FacetKind.genre, '剧情');
      profile.recordItem(
        id: 'core-undated',
        facets: {drama},
        weight: 3.0,
        now: t0,
      );
      vit = RecommendationEngine.evaluateVitalities(
        profile: profile,
        ledger: ledger,
        now: t0,
      );
      expect(vit[slice]!.stage, FacetLifecycleStage.core);
      expect(vit[drama]!.stage, FacetLifecycleStage.core);

      // Cooling via repeated unclicked exposures + dismissal.
      for (var i = 0; i < 8; i++) {
        ledger.recordExposures([
          RecommendCandidate(id: 'cool$i', facets: {mecha}),
        ], at: t0);
      }
      ledger.recordDismissal(facets: {mecha}, at: t0, hard: true);
      vit = RecommendationEngine.evaluateVitalities(
        profile: profile,
        ledger: ledger,
        now: t0,
      );
      expect(vit[mecha]!.stage, FacetLifecycleStage.cooling);

      // Cooling via time decay -> reviving on fresh return!
      final reviveLedger = TasteLedger();
      for (var i = 0; i < 4; i++) {
        reviveLedger.recordConversion(
          itemId: 'old$i',
          fallbackFacets: {sciFi},
          strength: 2.0,
          at: t0,
        );
      }
      final later = t0.add(const Duration(days: 45));
      var decayed = RecommendationEngine.evaluateVitalities(
        profile: TasteSeedProfile(),
        ledger: reviveLedger,
        now: later,
      );
      expect(decayed[sciFi]!.stage, FacetLifecycleStage.cooling);

      reviveLedger.recordConversion(
        itemId: 'back1',
        fallbackFacets: {sciFi},
        strength: 1.5,
        at: later,
      );
      decayed = RecommendationEngine.evaluateVitalities(
        profile: TasteSeedProfile(),
        ledger: reviveLedger,
        now: later.add(const Duration(hours: 6)),
      );
      expect(decayed[sciFi]!.stage, FacetLifecycleStage.reviving);
    },
  );

  test('round-trips JSON cleanly and ignores corrupt entries', () {
    final t0 = DateTime.utc(2026, 3, 1);
    final ledger = TasteLedger();
    final show = RecommendCandidate(id: 's1', facets: {sciFi, healing});
    ledger.recordExposures([show], at: t0);
    ledger.recordClick(show, at: t0, driver: RecommendationComponent.affinity);
    ledger.setOverride(healing, FacetOverride.boost, at: t0);

    final restored = TasteLedger.fromJson({
      ...ledger.toJson(),
      'f': {
        ...(ledger.toJson()['f']! as Map),
        'bad_key': {'i': 99},
      },
      'a': [
        ...(ledger.toJson()['a']! as List),
        {'bad': true},
      ],
    });
    expect(restored.facets.length, 2);
    expect(restored.facets[healing]!.override, FacetOverride.boost);
    expect(restored.facets[sciFi]!.clicks, 1);
    expect(restored.attributions.containsKey('s1'), isTrue);
  });
}
