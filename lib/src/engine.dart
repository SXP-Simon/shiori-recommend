import 'dart:math' as math;

import 'ledger.dart';
import 'models.dart';
import 'profile.dart';
import 'taxonomy.dart';

/// Stateless compositional recommender combining dual-memory affinity, facet
/// lifecycle vitality, Bayesian conversion lift, popularity/quality, and
/// exploration with MMR batch diversification.
abstract final class RecommendationEngine {
  /// Evaluates lifecycle vitality and local funnel conversion metrics for every
  /// facet known to either [profile] or [ledger] at [now].
  static Map<FacetKey, FacetVitality> evaluateVitalities({
    required TasteSeedProfile profile,
    TasteLedger? ledger,
    required DateTime now,
  }) {
    final nowMs = now.millisecondsSinceEpoch;
    final keys = <FacetKey>{...profile.allFacets, ...?ledger?.facets.keys};
    final result = <FacetKey, FacetVitality>{};
    for (final key in keys) {
      final raw = ledger?.facets[key];
      final entry = raw?.decayedAt(nowMs);
      final impressions = entry?.impressions ?? 0;
      final clicks = entry?.clicks ?? 0;
      final conversions = entry?.conversions ?? 0;
      final dismissals = entry?.dismissals ?? 0;
      final unclicked = entry?.unclickedStreak ?? 0.0;
      final override = entry?.override ?? FacetOverride.normal;

      final shortTerm = profile.shortBase(key) + (entry?.shortImpulse ?? 0.0);
      final longTerm = profile.longBase(key) + (entry?.longImpulse ?? 0.0);
      final blended = longTerm * 0.6 + shortTerm * 0.4;
      final rawAffinity = blended / (1.0 + blended.abs());
      final overrideShift = switch (override) {
        FacetOverride.boost => 0.35,
        FacetOverride.snooze => -0.45,
        FacetOverride.normal => 0.0,
      };
      final affinity = (rawAffinity + overrideShift).clamp(-1.0, 1.0);
      final momentumRatio = shortTerm / math.max(0.5, longTerm.abs());

      final fatigue =
          ((unclicked / 10.0) * 0.72 + math.min(0.45, dismissals * 0.18)).clamp(
            0.0,
            1.0,
          );

      final smoothedCtr = (clicks + 1.2) / (impressions + 8.0);
      final smoothedConv = (conversions + 0.45) / (impressions + 5.5);
      final baselineConv = 0.45 / 5.5;
      final conversionLift = ((smoothedConv - baselineConv) * 3.2).clamp(
        -0.25,
        0.45,
      );

      final lastEngaged = math.max(
        entry?.lastEngagedMs ?? 0,
        profile.lastSeedMs(key),
      );
      final daysSinceEngaged = lastEngaged <= 0
          ? 999.0
          : math.max(0.0, (nowMs - lastEngaged) / Duration.millisecondsPerDay);

      final coolingByFatigue = unclicked >= 6 && fatigue >= 0.52;
      final coolingByDecay =
          lastEngaged > 0 &&
          longTerm >= 0.85 &&
          shortTerm < 0.18 * longTerm &&
          daysSinceEngaged >= 40;
      final wasCooled = entry?.wasCooled == true;

      final FacetLifecycleStage stage;
      if (override == FacetOverride.snooze ||
          coolingByFatigue ||
          coolingByDecay) {
        stage = FacetLifecycleStage.cooling;
      } else if (wasCooled &&
          longTerm >= 1.1 &&
          (shortTerm >= 0.35 || daysSinceEngaged <= 7)) {
        stage = FacetLifecycleStage.reviving;
      } else if (override == FacetOverride.boost ||
          (shortTerm >= 0.55 &&
              shortTerm >= 0.42 * math.max(0.8, longTerm) &&
              fatigue < 0.45)) {
        stage = FacetLifecycleStage.rising;
      } else if (longTerm < 1.15 && impressions < 10 && affinity >= -0.1) {
        stage = FacetLifecycleStage.sprouting;
      } else {
        stage = FacetLifecycleStage.core;
      }

      result[key] = FacetVitality(
        facet: key,
        stage: stage,
        override: override,
        affinity: affinity,
        shortTerm: shortTerm,
        longTerm: longTerm,
        momentumRatio: momentumRatio,
        fatigue: fatigue,
        impressions: impressions,
        clicks: clicks,
        conversions: conversions,
        dismissals: dismissals,
        smoothedCtr: smoothedCtr,
        smoothedConversionRate: smoothedConv,
        conversionLift: conversionLift,
      );
    }
    return result;
  }

  /// Scores one [candidate] given precomputed [vitalities] and [flavor].
  static ScoreBreakdown scoreCandidate(
    RecommendCandidate candidate, {
    required TasteSeedProfile profile,
    required Map<FacetKey, FacetVitality> vitalities,
    required RecommendationFlavor flavor,
    double noise = 0.0,
    double batchPenalty = 0.0,
  }) {
    final facets = candidate.facets;
    var affinityRaw = 0.0;
    var vitalityRaw = 0.0;
    var fatigueRaw = 0.0;
    var noveltySum = 0.0;
    var conversionSum = 0.0;
    var hasRising = false;
    var hasReviving = false;
    var hasHighConversion = false;
    var hasSprouting = false;
    final matched = <FacetVitality>[];

    for (final key in facets) {
      final v = vitalities[key];
      if (v == null) {
        noveltySum += 0.9;
        continue;
      }
      matched.add(v);
      affinityRaw += v.affinity;
      fatigueRaw += v.fatigue;
      conversionSum += v.conversionLift;
      final stageBoost = switch (v.stage) {
        FacetLifecycleStage.reviving => 0.42,
        FacetLifecycleStage.rising => 0.34,
        FacetLifecycleStage.sprouting => 0.16,
        FacetLifecycleStage.core => 0.10,
        FacetLifecycleStage.cooling => -0.18,
      };
      vitalityRaw += stageBoost + v.conversionLift * 0.65;
      if (v.stage == FacetLifecycleStage.rising) hasRising = true;
      if (v.stage == FacetLifecycleStage.reviving) hasReviving = true;
      if (v.stage == FacetLifecycleStage.sprouting) hasSprouting = true;
      if (v.conversions > 0 && v.conversionLift >= 0.08) {
        hasHighConversion = true;
      }
      noveltySum += v.impressions < 4
          ? 0.72
          : (1.0 / (1.0 + v.impressions / 12.0));
    }

    final denom = math.sqrt(math.max(1, facets.length));
    affinityRaw /= denom;
    vitalityRaw /= denom;
    final avgFatigue = facets.isEmpty ? 0.0 : fatigueRaw / facets.length;
    final avgNovelty = facets.isEmpty ? 0.55 : noveltySum / facets.length;

    final familyKey = candidate.family.isNotEmpty
        ? candidate.family
        : (candidate.titles.isNotEmpty
              ? AnimeTaxonomy.familyOf(candidate.titles.first)
              : '');
    final family = familyKey.isEmpty ? null : profile.familyScore(familyKey);
    if (family != null) {
      affinityRaw += family.sign * 0.35;
    } else if (facets.isEmpty) {
      affinityRaw += profile.lexicalOverlap(candidate.titles);
    }
    if (profile.preferDub && candidate.hasDub) {
      affinityRaw += 0.22;
    }

    final qualityHeatRaw =
        (candidate.quality * 0.46 +
                candidate.trend * 0.38 +
                (candidate.seasonal ? 0.18 : 0.0))
            .clamp(0.0, 1.0);
    final explorationRaw = (avgNovelty * 0.72 + (candidate.seasonal ? 0.1 : 0))
        .clamp(0.0, 1.0);

    final affinityScore = affinityRaw * flavor.affinityWeight * 1.45;
    final vitalityScore = vitalityRaw * flavor.vitalityWeight * 1.35;
    final qualityHeatScore = qualityHeatRaw * flavor.qualityHeatWeight * 1.25;
    final explorationScore =
        (explorationRaw + math.max(0.0, conversionSum * 0.08)) *
        flavor.explorationWeight *
        1.15;
    final fatiguePenalty =
        avgFatigue * (flavor == RecommendationFlavor.discovery ? 0.28 : 0.16) +
        batchPenalty;
    final total =
        affinityScore +
        vitalityScore +
        qualityHeatScore +
        explorationScore -
        fatiguePenalty +
        noise;

    final positives = <RecommendationComponent, double>{
      RecommendationComponent.affinity: math.max(0.0, affinityScore),
      RecommendationComponent.vitality: math.max(0.0, vitalityScore),
      RecommendationComponent.qualityHeat: math.max(0.0, qualityHeatScore),
      RecommendationComponent.exploration: math.max(0.0, explorationScore),
    };
    final posSum = positives.values.fold(0.0, (a, b) => a + b);
    final shares = <RecommendationComponent, double>{
      for (final c in RecommendationComponent.values)
        c: posSum > 0
            ? positives[c]! / posSum
            : switch (c) {
                RecommendationComponent.qualityHeat => 1.0,
                _ => 0.0,
              },
    };
    var dominant = RecommendationComponent.qualityHeat;
    var topShare = -1.0;
    for (final c in RecommendationComponent.values) {
      if (shares[c]! > topShare) {
        topShare = shares[c]!;
        dominant = c;
      }
    }

    matched.sort((a, b) {
      final aW =
          a.affinity.abs() +
          a.conversionLift +
          (a.stage == FacetLifecycleStage.rising ? 0.3 : 0);
      final bW =
          b.affinity.abs() +
          b.conversionLift +
          (b.stage == FacetLifecycleStage.rising ? 0.3 : 0);
      return bW.compareTo(aW);
    });

    final PickReasonKind reason;
    if (hasReviving && dominant == RecommendationComponent.vitality) {
      reason = PickReasonKind.revivingMatch;
    } else if (hasRising &&
        (dominant == RecommendationComponent.vitality ||
            dominant == RecommendationComponent.affinity)) {
      reason = PickReasonKind.risingMatch;
    } else if (hasHighConversion) {
      reason = PickReasonKind.highConversion;
    } else if (dominant == RecommendationComponent.affinity &&
        matched.isNotEmpty) {
      reason = PickReasonKind.coreFavorite;
    } else if (dominant == RecommendationComponent.exploration ||
        (hasSprouting && avgNovelty > 0.55)) {
      reason = PickReasonKind.sproutingExplore;
    } else if (candidate.seasonal && candidate.trend >= 0.45) {
      reason = PickReasonKind.seasonalPopular;
    } else {
      reason = PickReasonKind.acclaimedGem;
    }

    return ScoreBreakdown(
      affinityScore: affinityScore,
      vitalityScore: vitalityScore,
      qualityHeatScore: qualityHeatScore,
      explorationScore: explorationScore,
      fatiguePenalty: fatiguePenalty,
      totalScore: total,
      shares: shares,
      dominantComponent: dominant,
      reasonKind: reason,
      matchedFacets: matched.take(3).toList(growable: false),
    );
  }

  /// Selects a diverse, without-replacement batch using Maximal Marginal
  /// Relevance (MMR), franchise deduplication, and periodic exploration slots.
  static List<RecommendedPick> rankBatch(
    Iterable<RecommendCandidate> pool,
    TasteSeedProfile profile,
    math.Random random, {
    TasteLedger? ledger,
    RecommendationFlavor flavor = RecommendationFlavor.balanced,
    DateTime? now,
    required int limit,
    Set<String> exclude = const {},
    Set<String> recent = const {},
    Set<String> older = const {},
    String? previousFirst,
    bool spotlight = false,
  }) {
    final clock = now ?? DateTime.now();
    final vitalities = evaluateVitalities(
      profile: profile,
      ledger: ledger,
      now: clock,
    );
    final seenIds = <String>{};
    final options = <RecommendedPick>[];
    for (final item in pool) {
      if (item.id.isEmpty ||
          exclude.contains(item.id) ||
          !seenIds.add(item.id) ||
          profile.isKnown(id: item.id, titles: item.titles)) {
        continue;
      }
      final batchPenalty = recent.contains(item.id)
          ? 5.0
          : older.contains(item.id)
          ? 2.5
          : 0.0;
      final noise = random.nextDouble() * (spotlight ? 0.18 : 0.28);
      final breakdown = scoreCandidate(
        item,
        profile: profile,
        vitalities: vitalities,
        flavor: flavor,
        noise: noise,
        batchPenalty: batchPenalty,
      );
      options.add(RecommendedPick(candidate: item, breakdown: breakdown));
    }

    final result = <RecommendedPick>[];
    final families = <String>{};
    final chosenFacets = <FacetKey>{};
    while (result.length < limit && options.isNotEmpty) {
      final explore =
          !spotlight &&
          flavor.explorationStride > 0 &&
          (result.length + 1) % flavor.explorationStride == 0;
      var best = 0;
      var highest = double.negativeInfinity;
      for (var i = 0; i < options.length; i++) {
        final pick = options[i];
        final item = pick.candidate;
        if (result.isEmpty && options.length > 1 && item.id == previousFirst) {
          continue;
        }
        var overlap = 0;
        for (final key in item.facets) {
          if (chosenFacets.contains(key)) overlap++;
        }
        final jaccard = item.facets.isEmpty
            ? 0.0
            : overlap / item.facets.length;
        var score =
            pick.score -
            jaccard *
                (explore
                    ? flavor.diversityPenalty * 1.8
                    : flavor.diversityPenalty);
        final stem = item.family.isNotEmpty
            ? item.family
            : (item.titles.isNotEmpty
                  ? AnimeTaxonomy.familyOf(item.titles.first)
                  : '');
        if (stem.isNotEmpty && families.contains(stem)) score -= 0.85;
        if (explore &&
            pick.breakdown.dominantComponent !=
                RecommendationComponent.affinity) {
          score += 0.28 + (1.0 - item.trend) * 0.16;
        }
        if (score > highest) {
          highest = score;
          best = i;
        }
      }
      final chosen = options.removeAt(best);
      result.add(chosen);
      final stem = chosen.candidate.family.isNotEmpty
          ? chosen.candidate.family
          : (chosen.candidate.titles.isNotEmpty
                ? AnimeTaxonomy.familyOf(chosen.candidate.titles.first)
                : '');
      if (stem.isNotEmpty) families.add(stem);
      chosenFacets.addAll(chosen.candidate.facets);
    }
    return result;
  }

  /// Builds a full [TastePortrait] snapshot for inspection and tuning.
  static TastePortrait buildPortrait({
    required TasteSeedProfile profile,
    TasteLedger? ledger,
    RecommendationFlavor flavor = RecommendationFlavor.balanced,
    DateTime? now,
    Iterable<ScoreBreakdown> sampleBreakdowns = const [],
  }) {
    final clock = now ?? DateTime.now();
    final vitalities = evaluateVitalities(
      profile: profile,
      ledger: ledger,
      now: clock,
    );
    var totalImp = 0;
    var totalClicks = 0;
    var totalConvs = 0;
    final byStage = <FacetLifecycleStage, List<FacetVitality>>{
      for (final stage in FacetLifecycleStage.values) stage: [],
    };
    for (final v in vitalities.values) {
      totalImp += v.impressions;
      totalClicks += v.clicks;
      totalConvs += v.conversions;
      byStage[v.stage]!.add(v);
    }
    int compareVitality(FacetVitality a, FacetVitality b) {
      final ao = a.override == FacetOverride.boost
          ? 2
          : (a.override == FacetOverride.snooze ? 0 : 1);
      final bo = b.override == FacetOverride.boost
          ? 2
          : (b.override == FacetOverride.snooze ? 0 : 1);
      if (ao != bo) return bo.compareTo(ao);
      final scoreA = a.affinity + a.conversionLift + a.shortTerm * 0.2;
      final scoreB = b.affinity + b.conversionLift + b.shortTerm * 0.2;
      if (scoreA != scoreB) return scoreB.compareTo(scoreA);
      return b.impressions.compareTo(a.impressions);
    }

    for (final list in byStage.values) {
      list.sort(compareVitality);
    }
    final all = vitalities.values.toList()..sort(compareVitality);
    final topConversions =
        vitalities.values
            .where((v) => v.impressions > 0 || v.conversions > 0)
            .toList()
          ..sort((a, b) {
            final c = b.conversions.compareTo(a.conversions);
            if (c != 0) return c;
            final r = b.smoothedConversionRate.compareTo(
              a.smoothedConversionRate,
            );
            return r != 0 ? r : b.clicks.compareTo(a.clicks);
          });

    final samples = sampleBreakdowns.toList();
    final componentShares = <RecommendationComponent, double>{};
    if (samples.isNotEmpty) {
      for (final c in RecommendationComponent.values) {
        final avg =
            samples.fold(0.0, (sum, b) => sum + (b.shares[c] ?? 0.0)) /
            samples.length;
        componentShares[c] = avg;
      }
    } else {
      componentShares[RecommendationComponent.affinity] = flavor.affinityWeight;
      componentShares[RecommendationComponent.vitality] = flavor.vitalityWeight;
      componentShares[RecommendationComponent.qualityHeat] =
          flavor.qualityHeatWeight;
      componentShares[RecommendationComponent.exploration] =
          flavor.explorationWeight;
    }

    return TastePortrait(
      flavor: flavor,
      totalImpressions: totalImp,
      totalClicks: totalClicks,
      totalConversions: totalConvs,
      overallCtr: totalImp > 0 ? (totalClicks / totalImp).clamp(0.0, 1.0) : 0.0,
      overallConversionRate: totalImp > 0
          ? (totalConvs / totalImp).clamp(0.0, 1.0)
          : 0.0,
      activeAttributions: ledger?.activeAttributionCount(clock) ?? 0,
      componentShares: componentShares,
      byStage: byStage,
      topConversionFacets: topConversions.take(8).toList(growable: false),
      allFacets: all,
    );
  }
}
