import 'taxonomy.dart';

/// Named component recipes controlling how much weight goes to stable taste,
/// lifecycle momentum, popularity/quality, and fresh exploration.
enum RecommendationFlavor {
  balanced(
    affinityWeight: 0.34,
    vitalityWeight: 0.24,
    qualityHeatWeight: 0.28,
    explorationWeight: 0.14,
    diversityPenalty: 0.22,
    explorationStride: 5,
  ),
  comfort(
    affinityWeight: 0.48,
    vitalityWeight: 0.20,
    qualityHeatWeight: 0.26,
    explorationWeight: 0.06,
    diversityPenalty: 0.14,
    explorationStride: 8,
  ),
  discovery(
    affinityWeight: 0.18,
    vitalityWeight: 0.22,
    qualityHeatWeight: 0.22,
    explorationWeight: 0.38,
    diversityPenalty: 0.38,
    explorationStride: 3,
  ),
  revival(
    affinityWeight: 0.24,
    vitalityWeight: 0.44,
    qualityHeatWeight: 0.22,
    explorationWeight: 0.10,
    diversityPenalty: 0.24,
    explorationStride: 5,
  );

  const RecommendationFlavor({
    required this.affinityWeight,
    required this.vitalityWeight,
    required this.qualityHeatWeight,
    required this.explorationWeight,
    required this.diversityPenalty,
    required this.explorationStride,
  });

  final double affinityWeight;
  final double vitalityWeight;
  final double qualityHeatWeight;
  final double explorationWeight;
  final double diversityPenalty;
  final int explorationStride;

  static RecommendationFlavor fromName(Object? raw) {
    for (final value in RecommendationFlavor.values) {
      if (value.name == raw) return value;
    }
    return RecommendationFlavor.balanced;
  }
}

/// Primary compositional ingredients explaining a recommendation score.
enum RecommendationComponent { affinity, vitality, qualityHeat, exploration }

/// Five living phases for a facet inside the user's local taste portrait.
enum FacetLifecycleStage { sprouting, rising, core, cooling, reviving }

/// Manual tuning override chosen inside the taste portrait lab.
enum FacetOverride {
  normal,
  boost,
  snooze;

  static FacetOverride fromName(Object? raw) {
    for (final value in FacetOverride.values) {
      if (value.name == raw) return value;
    }
    return FacetOverride.normal;
  }
}

/// Human-readable primary explanation category for a recommended title.
enum PickReasonKind {
  risingMatch,
  revivingMatch,
  coreFavorite,
  highConversion,
  sproutingExplore,
  seasonalPopular,
  acclaimedGem,
}

/// Minimal host-agnostic representation of a rankable anime candidate.
final class RecommendCandidate {
  const RecommendCandidate({
    required this.id,
    this.titles = const [],
    this.facets = const {},
    this.family = '',
    this.quality = 0.5,
    this.trend = 0.0,
    this.seasonal = false,
    this.hasDub = false,
    this.releaseYear,
  });

  final String id;
  final List<String> titles;
  final Set<FacetKey> facets;
  final String family;
  final double quality;
  final double trend;
  final bool seasonal;
  final bool hasDub;
  final int? releaseYear;

  /// Shrinks small rating samples toward a neutral prior so a single early
  /// high score does not outrank well-reviewed series.
  static double bayesianRating(
    double score,
    int votes, {
    double priorMean = 6.6,
    double priorWeight = 120,
  }) {
    if (!score.isFinite || score <= 0 || score > 10) return 0.5;
    final n = votes.clamp(0, 100000);
    final adjusted = (n * score + priorWeight * priorMean) / (n + priorWeight);
    return ((adjusted - 4.6) / 4.0).clamp(0.0, 1.0);
  }
}

/// Snapshot of one facet's lifecycle state, momentum, and local funnel stats.
final class FacetVitality {
  const FacetVitality({
    required this.facet,
    required this.stage,
    required this.override,
    required this.affinity,
    required this.shortTerm,
    required this.longTerm,
    required this.momentumRatio,
    required this.fatigue,
    required this.impressions,
    required this.clicks,
    required this.conversions,
    required this.dismissals,
    required this.smoothedCtr,
    required this.smoothedConversionRate,
    required this.conversionLift,
  });

  final FacetKey facet;
  final FacetLifecycleStage stage;
  final FacetOverride override;
  final double affinity;
  final double shortTerm;
  final double longTerm;
  final double momentumRatio;
  final double fatigue;
  final int impressions;
  final int clicks;
  final int conversions;
  final int dismissals;
  final double smoothedCtr;
  final double smoothedConversionRate;
  final double conversionLift;

  /// Normalized visual strength in `[0, 1]` suitable for progress meters.
  double get strength =>
      ((affinity.clamp(-1.0, 1.0) + 1.0) * 0.5).clamp(0.0, 1.0);
}

/// High-level poetic archetype describing the user's current local taste.
enum TasteArchetypeKind {
  coldStart,
  connoisseur,
  trendsetter,
  revivalist,
  explorer,
  polymath,
}

/// Protective recommendation health diagnostics detected on device.
enum TasteGuardrailKind {
  coldStart,
  echoChamber,
  browsingFatigue,
  overFiltered,
}

/// Synthesized persona snapshot summarizing the shape and maturity of a
/// viewer's local taste portrait.
final class TastePersona {
  const TastePersona({
    required this.archetype,
    this.primaryFacet,
    this.secondaryFacet,
    required this.diversityScore,
    required this.explorationRatio,
    required this.maturityLevel,
  });

  final TasteArchetypeKind archetype;
  final FacetVitality? primaryFacet;
  final FacetVitality? secondaryFacet;

  /// Normalized Shannon entropy in `[0, 1]` across active positive facets.
  final double diversityScore;

  /// Share of recommendation score coming from exploration in `[0, 1]`.
  final double explorationRatio;

  /// Maturity tier from `0` (cold start) to `3` (flourishing).
  final int maturityLevel;
}

/// Compositional breakdown describing why a candidate received its score.
final class ScoreBreakdown {
  const ScoreBreakdown({
    required this.affinityScore,
    required this.vitalityScore,
    required this.qualityHeatScore,
    required this.explorationScore,
    required this.fatiguePenalty,
    this.sequelPenalty = 0.0,
    required this.totalScore,
    required this.shares,
    required this.dominantComponent,
    required this.reasonKind,
    required this.matchedFacets,
  });

  final double affinityScore;
  final double vitalityScore;
  final double qualityHeatScore;
  final double explorationScore;
  final double fatiguePenalty;

  /// Extra penalty applied to explicit sequels from unseen franchises.
  final double sequelPenalty;
  final double totalScore;

  /// Normalized positive component weights summing to 1.0.
  final Map<RecommendationComponent, double> shares;
  final RecommendationComponent dominantComponent;
  final PickReasonKind reasonKind;

  /// Top contributing facets (at most 3) sorted by relevance.
  final List<FacetVitality> matchedFacets;
}

/// Ranked candidate paired with its explainable [ScoreBreakdown].
final class RecommendedPick {
  const RecommendedPick({required this.candidate, required this.breakdown});

  final RecommendCandidate candidate;
  final ScoreBreakdown breakdown;

  double get score => breakdown.totalScore;
}

/// Aggregated on-device taste portrait snapshot for the Recommendation Lab.
final class TastePortrait {
  const TastePortrait({
    required this.flavor,
    required this.totalImpressions,
    required this.totalClicks,
    required this.totalConversions,
    required this.overallCtr,
    required this.overallConversionRate,
    required this.activeAttributions,
    required this.componentShares,
    required this.byStage,
    required this.topConversionFacets,
    required this.allFacets,
    this.persona = const TastePersona(
      archetype: TasteArchetypeKind.coldStart,
      diversityScore: 0.0,
      explorationRatio: 0.14,
      maturityLevel: 0,
    ),
    this.activeGuardrails = const [],
    this.starterSeeds = const {},
    this.activePresets = const {},
  });

  final RecommendationFlavor flavor;
  final int totalImpressions;
  final int totalClicks;
  final int totalConversions;
  final double overallCtr;
  final double overallConversionRate;
  final int activeAttributions;
  final Map<RecommendationComponent, double> componentShares;
  final Map<FacetLifecycleStage, List<FacetVitality>> byStage;
  final List<FacetVitality> topConversionFacets;
  final List<FacetVitality> allFacets;
  final TastePersona persona;
  final List<TasteGuardrailKind> activeGuardrails;
  final Set<FacetKey> starterSeeds;
  final Set<TastePresetKind> activePresets;

  /// Content-taste facets only, excluding format, era, source medium, and studios.
  List<FacetVitality> get topicalFacets =>
      allFacets.where((v) => v.facet.kind.isTopical).toList(growable: false);
}
