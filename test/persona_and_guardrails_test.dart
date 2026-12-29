import 'dart:math' as math;

import 'package:shiori_recommend/shiori_recommend.dart';
import 'package:test/test.dart';

void main() {
  final base = DateTime.utc(2026, 12, 1);

  test('AnimeTaxonomy.isLikelySequel detects explicit sequels only', () {
    expect(AnimeTaxonomy.isLikelySequel(['Frieren Season 2']), isTrue);
    expect(
      AnimeTaxonomy.isLikelySequel(['Attack on Titan 2nd Season']),
      isTrue,
    );
    expect(AnimeTaxonomy.isLikelySequel(['Spy x Family Part 2']), isTrue);
    expect(AnimeTaxonomy.isLikelySequel(['Re:Zero Cour 2']), isTrue);
    expect(AnimeTaxonomy.isLikelySequel(['Kaguya-sama S3']), isTrue);
    expect(AnimeTaxonomy.isLikelySequel(['Mob Psycho 100 III']), isTrue);
    expect(AnimeTaxonomy.isLikelySequel(['某科学超电磁炮 第二季']), isTrue);
    expect(AnimeTaxonomy.isLikelySequel(['咒术回战 续篇']), isTrue);
    expect(AnimeTaxonomy.isLikelySequel(['进击的巨人 后篇']), isTrue);

    expect(AnimeTaxonomy.isLikelySequel(['Frieren Season 1']), isFalse);
    expect(AnimeTaxonomy.isLikelySequel(['1st Season']), isFalse);
    expect(AnimeTaxonomy.isLikelySequel(['Part 1']), isFalse);
    expect(AnimeTaxonomy.isLikelySequel(['第一季']), isFalse);
    expect(AnimeTaxonomy.isLikelySequel(['Violet Evergarden']), isFalse);
    expect(AnimeTaxonomy.isLikelySequel(['Vivy']), isFalse);
    expect(AnimeTaxonomy.isLikelySequel(['Mob Psycho 100']), isFalse);
  });

  test('unseen-franchise sequel penalty spares watched franchises', () {
    const sciFi = FacetKey(FacetKind.genre, '科幻');
    final profile = TasteSeedProfile();
    profile.recordItem(
      id: 'watched-1',
      titles: ['Star Odyssey'],
      facets: {sciFi},
      weight: 2.0,
      updatedAt: base,
      now: base,
    );
    final vitalities = RecommendationEngine.evaluateVitalities(
      profile: profile,
      now: base,
    );

    final unseenSequel = RecommendCandidate(
      id: 'other-s2',
      titles: ['Mecha Horizon Season 2'],
      facets: {sciFi},
      quality: 0.85,
      trend: 0.8,
    );
    final unseenOriginal = RecommendCandidate(
      id: 'other-s1',
      titles: ['Mecha Horizon'],
      facets: {sciFi},
      quality: 0.85,
      trend: 0.8,
    );
    final watchedSequel = RecommendCandidate(
      id: 'star-s2',
      titles: ['Star Odyssey Season 2'],
      facets: {sciFi},
      quality: 0.85,
      trend: 0.8,
    );

    final unseenS2Score = RecommendationEngine.scoreCandidate(
      unseenSequel,
      profile: profile,
      vitalities: vitalities,
      flavor: RecommendationFlavor.balanced,
    );
    final unseenS1Score = RecommendationEngine.scoreCandidate(
      unseenOriginal,
      profile: profile,
      vitalities: vitalities,
      flavor: RecommendationFlavor.balanced,
    );
    final watchedS2Score = RecommendationEngine.scoreCandidate(
      watchedSequel,
      profile: profile,
      vitalities: vitalities,
      flavor: RecommendationFlavor.balanced,
    );

    expect(unseenS2Score.sequelPenalty, closeTo(0.58, 0.001));
    expect(unseenS1Score.sequelPenalty, 0.0);
    expect(watchedS2Score.sequelPenalty, 0.0);
    expect(unseenS1Score.totalScore, greaterThan(unseenS2Score.totalScore));
    expect(watchedS2Score.totalScore, greaterThan(unseenS2Score.totalScore));
  });

  test('exploration applies quality floor so acclaimed novel picks win', () {
    const mystery = FacetKey(FacetKind.genre, '悬疑');
    const fantasy = FacetKey(FacetKind.genre, '奇幻');
    final profile = TasteSeedProfile();
    profile.recordItem(
      id: 'seed-1',
      titles: ['Fantasy Tale'],
      facets: {fantasy},
      weight: 2.0,
      updatedAt: base,
      now: base,
    );
    final vitalities = RecommendationEngine.evaluateVitalities(
      profile: profile,
      now: base,
    );

    final highQualityNovel = RecommendCandidate(
      id: 'novel-good',
      titles: ['Fog Harbor Mystery'],
      facets: {mystery},
      quality: 0.90,
      trend: 0.30,
    );
    final lowQualityNovel = RecommendCandidate(
      id: 'novel-poor',
      titles: ['Filler Mystery'],
      facets: {mystery},
      quality: 0.15,
      trend: 0.30,
    );
    final highScore = RecommendationEngine.scoreCandidate(
      highQualityNovel,
      profile: profile,
      vitalities: vitalities,
      flavor: RecommendationFlavor.discovery,
    );
    final lowScore = RecommendationEngine.scoreCandidate(
      lowQualityNovel,
      profile: profile,
      vitalities: vitalities,
      flavor: RecommendationFlavor.discovery,
    );

    expect(highScore.explorationScore, greaterThan(lowScore.explorationScore));
    expect(highScore.totalScore, greaterThan(lowScore.totalScore));

    final ranked = RecommendationEngine.rankBatch(
      [
        RecommendCandidate(
          id: 'core-1',
          titles: ['Fantasy A'],
          facets: {fantasy},
          quality: 0.85,
        ),
        RecommendCandidate(
          id: 'core-2',
          titles: ['Fantasy B'],
          facets: {fantasy},
          quality: 0.84,
        ),
        lowQualityNovel,
        highQualityNovel,
      ],
      profile,
      math.Random(7),
      flavor: RecommendationFlavor.discovery,
      now: base,
      limit: 4,
    );
    final goodIdx = ranked.indexWhere((p) => p.candidate.id == 'novel-good');
    final poorIdx = ranked.indexWhere((p) => p.candidate.id == 'novel-poor');
    expect(goodIdx, lessThan(poorIdx));
  });

  test(
    'guardrails detect coldStart, echoChamber, browsingFatigue, and overFiltered',
    () {
      const sciFi = FacetKey(FacetKind.genre, '科幻');
      const fantasy = FacetKey(FacetKind.genre, '奇幻');
      const comedy = FacetKey(FacetKind.genre, '喜剧');
      const mystery = FacetKey(FacetKind.genre, '悬疑');
      const drama = FacetKey(FacetKind.genre, '剧情');

      // Cold start
      final emptyPortrait = RecommendationEngine.buildPortrait(
        profile: TasteSeedProfile(),
        ledger: TasteLedger(),
        now: base,
      );
      expect(emptyPortrait.persona.archetype, TasteArchetypeKind.coldStart);
      expect(
        emptyPortrait.activeGuardrails,
        contains(TasteGuardrailKind.coldStart),
      );
      expect(emptyPortrait.persona.maturityLevel, 0);

      // Echo chamber + browsing fatigue + overFiltered
      final profile = TasteSeedProfile();
      for (final (id, facet) in [
        ('p1', sciFi),
        ('p2', fantasy),
        ('p3', comedy),
      ]) {
        profile.recordItem(
          id: id,
          titles: [id],
          facets: {facet},
          weight: 1.5,
          updatedAt: base,
          now: base,
        );
      }
      final ledger = TasteLedger();
      for (var i = 0; i < 12; i++) {
        ledger.recordExposures([
          RecommendCandidate(id: 'exp-$i', facets: {sciFi, fantasy}),
        ], at: base);
      }
      ledger.recordExposures([
        RecommendCandidate(id: 'exp-x', facets: {comedy}),
      ], at: base);
      ledger.setOverride(mystery, FacetOverride.snooze, at: base);
      ledger.setOverride(drama, FacetOverride.snooze, at: base);
      ledger.setOverride(comedy, FacetOverride.snooze, at: base);

      final stressed = RecommendationEngine.buildPortrait(
        profile: profile,
        ledger: ledger,
        now: base,
      );
      expect(
        stressed.activeGuardrails,
        contains(TasteGuardrailKind.echoChamber),
      );
      expect(
        stressed.activeGuardrails,
        contains(TasteGuardrailKind.browsingFatigue),
      );
      expect(
        stressed.activeGuardrails,
        contains(TasteGuardrailKind.overFiltered),
      );
    },
  );

  test(
    'toggleStarterFacet, relieveFatigue, and persona archetypes work cleanly',
    () {
      final ledger = TasteLedger();
      final seededA = AnimeTaxonomy.starterFacets[0]; // 科幻
      final seededB = AnimeTaxonomy.starterFacets[1]; // 奇幻
      final seededC = AnimeTaxonomy.starterFacets[2]; // 日常
      final seededD = AnimeTaxonomy.starterFacets[3]; // 悬疑

      expect(ledger.toggleStarterFacet(seededA, at: base), isTrue);
      expect(ledger.isStarterSeeded(seededA), isTrue);
      expect(ledger.toggleStarterFacet(seededA, at: base), isFalse);
      expect(ledger.isStarterSeeded(seededA), isFalse);
      expect(ledger.facets, isEmpty);

      // Seed four diverse starter facets -> leaves coldStart
      for (final f in [seededA, seededB, seededC, seededD]) {
        ledger.toggleStarterFacet(f, at: base);
      }
      final seededPortrait = RecommendationEngine.buildPortrait(
        profile: TasteSeedProfile(),
        ledger: ledger,
        flavor: RecommendationFlavor.balanced,
        now: base,
      );
      expect(seededPortrait.starterSeeds.length, 4);
      expect(
        seededPortrait.activeGuardrails,
        isNot(contains(TasteGuardrailKind.coldStart)),
      );
      expect(seededPortrait.persona.diversityScore, greaterThan(0.9));

      // Explorer archetype
      final explorerPortrait = RecommendationEngine.buildPortrait(
        profile: TasteSeedProfile(),
        ledger: ledger,
        flavor: RecommendationFlavor.discovery,
        now: base,
      );
      expect(explorerPortrait.persona.archetype, TasteArchetypeKind.explorer);

      // Relieve fatigue clears streaks and optional snoozes while preserving conversions
      ledger.recordClick(
        RecommendCandidate(id: 'item-1', facets: {seededA}),
        at: base,
      );
      ledger.recordConversion(
        itemId: 'item-1',
        fallbackFacets: {seededA},
        at: base,
      );
      for (var i = 0; i < 8; i++) {
        ledger.recordExposures([
          RecommendCandidate(id: 'fat-$i', facets: {seededB}),
        ], at: base);
      }
      ledger.setOverride(seededC, FacetOverride.snooze, at: base);
      expect(ledger.facets[seededB]!.unclickedStreak, greaterThanOrEqualTo(8));
      ledger.relieveFatigue(unsnooze: true, at: base);
      expect(ledger.facets[seededB]!.unclickedStreak, 0);
      expect(ledger.facets[seededC]!.override, FacetOverride.normal);
      expect(ledger.facets[seededA]!.conversions, 1);

      // Revivalist archetype when a long-term facet wakes back up
      final revivalProfile = TasteSeedProfile();
      revivalProfile.recordItem(
        id: 'old-1',
        titles: ['Ancient Sky'],
        facets: {seededA},
        weight: 4.0,
        updatedAt: base.subtract(const Duration(days: 60)),
        now: base,
      );
      revivalProfile.recordItem(
        id: 'core-1',
        titles: ['Quiet Garden'],
        facets: {seededB},
        weight: 2.0,
        updatedAt: base.subtract(const Duration(days: 5)),
        now: base,
      );
      final revivalLedger = TasteLedger();
      for (var i = 0; i < 8; i++) {
        revivalLedger.recordExposures([
          RecommendCandidate(id: 'r-$i', facets: {seededA}),
        ], at: base.subtract(const Duration(days: 2)));
      }
      revivalLedger.recordClick(
        RecommendCandidate(id: 'r-hit', facets: {seededA}),
        at: base,
      );
      final revivalPortrait = RecommendationEngine.buildPortrait(
        profile: revivalProfile,
        ledger: revivalLedger,
        flavor: RecommendationFlavor.revival,
        now: base,
      );
      expect(revivalPortrait.persona.archetype, TasteArchetypeKind.revivalist);
    },
  );

  test('TastePreset bundles toggle cleanly and populate portrait fields', () {
    final ledger = TasteLedger();
    final cozy = AnimeTaxonomy.presets.firstWhere(
      (p) => p.kind == TastePresetKind.cozyEveryday,
    );
    final youth = AnimeTaxonomy.presets.firstWhere(
      (p) => p.kind == TastePresetKind.youthRomance,
    );

    expect(AnimeTaxonomy.presets.length, 5);
    expect(ledger.isPresetActive(cozy), isFalse);
    expect(ledger.togglePreset(cozy, at: base), isTrue);
    expect(ledger.isPresetActive(cozy), isTrue);

    // Toggle a second bundle containing non-starterFacets (校园 / 群像)
    expect(ledger.togglePreset(youth, at: base), isTrue);
    final activePortrait = RecommendationEngine.buildPortrait(
      profile: TasteSeedProfile(),
      ledger: ledger,
      now: base,
    );
    expect(
      activePortrait.activePresets,
      containsAll([TastePresetKind.cozyEveryday, TastePresetKind.youthRomance]),
    );
    expect(
      activePortrait.starterSeeds,
      contains(const FacetKey(FacetKind.genre, '校园')),
    );
    expect(
      activePortrait.starterSeeds,
      contains(const FacetKey(FacetKind.theme, '群像')),
    );

    // Toggling off clears only that bundle's seeded entries
    expect(ledger.togglePreset(cozy, at: base), isFalse);
    expect(ledger.isPresetActive(cozy), isFalse);
    expect(ledger.isPresetActive(youth), isTrue);
  });

  test('topicalFacets and persona exclude TV/era/origin/studio metadata', () {
    const tv = FacetKey(FacetKind.format, 'TV');
    const era = FacetKey(FacetKind.era, '2025+');
    const manga = FacetKey(FacetKind.origin, '漫画改');
    const studio = FacetKey(FacetKind.studio, 'Studio Comet');
    const sciFi = FacetKey(FacetKind.genre, '科幻');
    const mystery = FacetKey(FacetKind.genre, '悬疑');

    expect(tv.kind.isTopical, isFalse);
    expect(era.kind.isTopical, isFalse);
    expect(manga.kind.isTopical, isFalse);
    expect(studio.kind.isTopical, isFalse);
    expect(sciFi.kind.isTopical, isTrue);

    final profile = TasteSeedProfile();
    for (var i = 0; i < 6; i++) {
      profile.recordItem(
        id: 'item-$i',
        titles: ['Show $i'],
        facets: {
          tv,
          era,
          manga,
          studio,
          if (i < 2) sciFi else if (i == 2) mystery,
        },
        weight: 2.0,
        updatedAt: base,
        now: base,
      );
    }
    final portrait = RecommendationEngine.buildPortrait(
      profile: profile,
      ledger: TasteLedger(),
      now: base,
    );
    expect(portrait.topicalFacets.every((v) => v.facet.kind.isTopical), isTrue);
    expect(portrait.persona.primaryFacet?.facet.kind.isTopical, isTrue);
    expect(portrait.persona.secondaryFacet?.facet.kind.isTopical, isTrue);
    expect(portrait.persona.primaryFacet?.facet, isNot(tv));
    expect(portrait.persona.primaryFacet?.facet, isNot(era));
    expect(portrait.persona.primaryFacet?.facet, isNot(manga));
    expect(portrait.persona.primaryFacet?.facet, isNot(studio));
  });

  test(
    'expanded Bangumi and AniList catalog resolves aliases and supports search',
    () {
      expect(AnimeTaxonomy.topicalCatalog.length, greaterThanOrEqualTo(80));
      expect(
        AnimeTaxonomy.facetsForKind(FacetKind.genre).length,
        greaterThanOrEqualTo(33),
      );
      expect(AnimeTaxonomy.facetsForKind(FacetKind.era).length, 5);
      expect(AnimeTaxonomy.facetsForKind(FacetKind.studio), isEmpty);

      expect(
        AnimeTaxonomy.resolve('Iyashikei'),
        const FacetKey(FacetKind.mood, '治愈'),
      );
      expect(
        AnimeTaxonomy.resolve('CGDCT'),
        const FacetKey(FacetKind.genre, '轻百'),
      );
      expect(
        AnimeTaxonomy.resolve('芳文社'),
        const FacetKey(FacetKind.genre, '轻百'),
      );
      expect(
        AnimeTaxonomy.resolve('Time Manipulation'),
        const FacetKey(FacetKind.setting, '时间循环'),
      );
      expect(
        AnimeTaxonomy.resolve('Ensemble Cast'),
        const FacetKey(FacetKind.theme, '群像'),
      );
      expect(
        AnimeTaxonomy.resolve('Space'),
        const FacetKey(FacetKind.setting, '太空'),
      );
      expect(
        AnimeTaxonomy.resolve('萝卜'),
        const FacetKey(FacetKind.genre, '机战'),
      );
      expect(
        AnimeTaxonomy.resolve('智斗'),
        const FacetKey(FacetKind.genre, '智斗'),
      );
      expect(
        AnimeTaxonomy.resolve('轻改'),
        const FacetKey(FacetKind.origin, '小说改'),
      );

      const cgdct = FacetKey(FacetKind.genre, '轻百');
      expect(cgdct.matchesQuery(''), isTrue);
      expect(cgdct.matchesQuery('cgd'), isTrue);
      expect(cgdct.matchesQuery('轻百'), isTrue);
      expect(cgdct.matchesQuery('cyber'), isFalse);
    },
  );
}
