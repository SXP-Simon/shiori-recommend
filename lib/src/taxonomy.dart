/// Semantic dimension of an anime feature facet.
enum FacetKind {
  genre,
  setting,
  mood,
  origin,
  format,
  era,
  studio,
  theme;

  /// Whether this dimension represents content taste rather than format,
  /// release era, source medium, or studio metadata.
  bool get isTopical => switch (this) {
    FacetKind.genre ||
    FacetKind.setting ||
    FacetKind.mood ||
    FacetKind.theme => true,
    FacetKind.origin ||
    FacetKind.format ||
    FacetKind.era ||
    FacetKind.studio => false,
  };
}

/// Canonical, language-independent feature key shared across catalogs.
final class FacetKey {
  const FacetKey(this.kind, this.id);

  final FacetKind kind;
  final String id;

  String get storageKey => '${kind.name}:$id';

  /// Parses a serialized [storageKey], returning `null` for malformed input.
  static FacetKey? tryParse(String raw) {
    final sep = raw.indexOf(':');
    if (sep <= 0 || sep >= raw.length - 1) return null;
    final kindName = raw.substring(0, sep);
    final id = raw.substring(sep + 1).trim();
    if (id.isEmpty || id.length > 48) return null;
    for (final kind in FacetKind.values) {
      if (kind.name == kindName) return FacetKey(kind, id);
    }
    return null;
  }

  /// Returns `true` when [query] is empty or matches the Chinese or English label.
  bool matchesQuery(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return label(chinese: true).toLowerCase().contains(q) ||
        label(chinese: false).toLowerCase().contains(q);
  }

  /// Localized display label for this facet value.
  String label({required bool chinese}) => switch (kind) {
    FacetKind.era =>
      chinese
          ? (AnimeTaxonomy._eraZh[id] ?? id)
          : (AnimeTaxonomy._eraEn[id] ?? id),
    _ => chinese ? id : (AnimeTaxonomy._enLabels[id] ?? id),
  };

  /// Localized category name for this facet's [kind].
  String kindLabel({required bool chinese}) => switch (kind) {
    FacetKind.genre => chinese ? '题材' : 'Genre',
    FacetKind.setting => chinese ? '设定' : 'Setting',
    FacetKind.mood => chinese ? '氛围' : 'Mood',
    FacetKind.origin => chinese ? '原作' : 'Origin',
    FacetKind.format => chinese ? '形式' : 'Format',
    FacetKind.era => chinese ? '年代' : 'Era',
    FacetKind.studio => chinese ? '制作' : 'Studio',
    FacetKind.theme => chinese ? '特色' : 'Theme',
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FacetKey && kind == other.kind && id == other.id;

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => storageKey;
}

/// Ready-to-use taste bundles for one-tap cold-start preference selection.
enum TastePresetKind {
  cozyEveryday,
  actionHype,
  mysteryTwists,
  sciFiFantasy,
  youthRomance,
}

/// Immutable bundle mapping a [TastePresetKind] to canonical [FacetKey] tags.
final class TastePreset {
  const TastePreset({required this.kind, required this.facets});

  final TastePresetKind kind;
  final List<FacetKey> facets;
}

/// Canonical bilingual anime taxonomy mapping Bangumi, AniList, and source
/// labels into structured [FacetKey] values without duplicating tag tables in
/// host applications.
abstract final class AnimeTaxonomy {
  static const Map<FacetKind, List<(String zh, String en)>> _canonical = {
    FacetKind.genre: [
      ('科幻', 'Sci-Fi'),
      ('喜剧', 'Comedy'),
      ('百合', 'Yuri'),
      ('校园', 'School'),
      ('惊悚', 'Thriller'),
      ('后宫', 'Harem'),
      ('机战', 'Mecha'),
      ('悬疑', 'Mystery'),
      ('恋爱', 'Romance'),
      ('奇幻', 'Fantasy'),
      ('推理', 'Detective'),
      ('运动', 'Sports'),
      ('耽美', 'BL'),
      ('音乐', 'Music'),
      ('战斗', 'Action'),
      ('冒险', 'Adventure'),
      ('萌系', 'Cute'),
      ('穿越', 'Time Travel'),
      ('玄幻', 'Eastern Fantasy'),
      ('乙女', 'Otome'),
      ('恐怖', 'Horror'),
      ('历史', 'Historical'),
      ('日常', 'Slice of Life'),
      ('剧情', 'Drama'),
      ('武侠', 'Wuxia'),
      ('美食', 'Gourmet'),
      ('职场', 'Workplace'),
      ('轻百', 'CGDCT'),
      ('智斗', 'Mind Games'),
      ('公路', 'Road Trip'),
      ('社团', 'School Club'),
      ('家庭', 'Family'),
      ('军事', 'Military'),
    ],
    FacetKind.setting: [
      ('异世界', 'Isekai'),
      ('魔法少女', 'Mahou Shoujo'),
      ('超能力', 'Supernatural'),
      ('偶像', 'Idol'),
      ('乐队', 'Band'),
      ('赛博朋克', 'Cyberpunk'),
      ('末世', 'Post-Apocalyptic'),
      ('网游', 'VR / Gaming'),
      ('宫廷', 'Royal Court'),
      ('都市', 'Urban'),
      ('性转', 'Gender Bender'),
      ('龙傲天', 'OP Protagonist'),
      ('凤傲天', 'OP Heroine'),
      ('太空', 'Space'),
      ('蒸汽朋克', 'Steampunk'),
      ('反乌托邦', 'Dystopian'),
      ('架空', 'Alternate World'),
      ('克苏鲁', 'Cosmic Horror'),
      ('时间循环', 'Time Loop'),
    ],
    FacetKind.mood: [
      ('热血', 'Shonen Energy'),
      ('治愈', 'Healing'),
      ('温情', 'Heartwarming'),
      ('催泪', 'Tearjerker'),
      ('纯爱', 'Wholesome Romance'),
      ('友情', 'Friendship'),
      ('致郁', 'Melancholic'),
      ('悬念', 'Suspense'),
      ('荒诞', 'Absurdist'),
      ('浪漫', 'Romantic'),
    ],
    FacetKind.origin: [
      ('原创', 'Original'),
      ('漫画改', 'Manga'),
      ('小说改', 'Light Novel'),
      ('游戏改', 'Video Game'),
    ],
    FacetKind.format: [
      ('TV', 'TV'),
      ('剧场版', 'Movie'),
      ('OVA', 'OVA'),
      ('WEB', 'ONA / Web'),
      ('短片', 'Short'),
    ],
    FacetKind.theme: [
      ('群像', 'Ensemble'),
      ('美少女', 'Bishoujo'),
      ('美少年', 'Bishonen'),
      ('兽耳', 'Kemonomimi'),
      ('傲娇', 'Tsundere'),
      ('吸血鬼', 'Vampire'),
      ('电波', 'Avant-Garde'),
      ('动物', 'Animals'),
      ('僵尸', 'Zombies'),
      ('3D', '3D CG'),
      ('三渲二', 'Cel-Shaded 3D'),
      ('定格', 'Stop Motion'),
      ('水墨', 'Ink Wash'),
      ('少年向', 'Shounen'),
      ('少女向', 'Shoujo'),
      ('青年向', 'Seinen'),
      ('女性向', 'Josei'),
      ('大女主', 'Female Lead'),
      ('反派', 'Anti-Hero'),
      ('青梅竹马', 'Childhood Friends'),
      ('生存', 'Survival'),
      ('复仇', 'Revenge'),
      ('成长', 'Coming of Age'),
    ],
  };

  static final Map<String, FacetKey> _index = _buildIndex();
  static final Map<String, String> _enLabels = _buildEnLabels();

  static final Map<FacetKind, List<FacetKey>> _byKind = {
    for (final entry in _canonical.entries)
      entry.key: List.unmodifiable([
        for (final (zh, _) in entry.value) FacetKey(entry.key, zh),
      ]),
    FacetKind.era: List.unmodifiable([
      for (final id in _eraZh.keys) FacetKey(FacetKind.era, id),
    ]),
  };

  static final List<FacetKey> _topicalCatalog = List.unmodifiable([
    ...?_byKind[FacetKind.genre],
    ...?_byKind[FacetKind.setting],
    ...?_byKind[FacetKind.mood],
    ...?_byKind[FacetKind.theme],
  ]);

  /// Returns canonical [FacetKey] entries for [kind] (empty for dynamic studios).
  static List<FacetKey> facetsForKind(FacetKind kind) =>
      _byKind[kind] ?? const [];

  /// All canonical content-taste facets across genre, setting, mood, and theme.
  static List<FacetKey> get topicalCatalog => _topicalCatalog;

  static const Map<String, String> _eraZh = {
    '2025+': '近期新番',
    '2020s': '2020年代',
    '2010s': '2010年代',
    '2000s': '2000年代',
    'classic': '经典老番',
  };

  static const Map<String, String> _eraEn = {
    '2025+': 'Recent',
    '2020s': '2020s',
    '2010s': '2010s',
    '2000s': '2000s',
    'classic': 'Classic',
  };

  static const Map<String, String> _aliases = {
    'action': '战斗',
    '动作': '战斗',
    'adventure': '冒险',
    'comedy': '喜剧',
    '搞笑': '喜剧',
    'drama': '剧情',
    'fantasy': '奇幻',
    'horror': '恐怖',
    'isekai': '异世界',
    'mecha': '机战',
    'music': '音乐',
    'mystery': '悬疑',
    'psychological': '悬疑',
    '心理': '悬疑',
    'romance': '恋爱',
    '爱情': '恋爱',
    'sci-fi': '科幻',
    'scifi': '科幻',
    'slice of life': '日常',
    'sports': '运动',
    'supernatural': '超能力',
    'thriller': '惊悚',
    'school': '校园',
    'mahou shoujo': '魔法少女',
    'magical girl': '魔法少女',
    'original': '原创',
    'manga': '漫画改',
    '漫改': '漫画改',
    'light novel': '小说改',
    'novel': '小说改',
    '轻小说改': '小说改',
    'video game': '游戏改',
    'game': '游戏改',
    'tv': 'TV',
    'tv_short': '短片',
    'tv short': '短片',
    'short': '短片',
    'movie': '剧场版',
    'film': '剧场版',
    'ova': 'OVA',
    'ona': 'WEB',
    'web': 'WEB',
    'special': 'OVA',
    'bl': '耽美',
    'gl': '百合',
    'yuri': '百合',
    'harem': '后宫',
    'idol': '偶像',
    'band': '乐队',
    'cyberpunk': '赛博朋克',
    'gourmet': '美食',
    'historical': '历史',
    'workplace': '职场',
    'shounen': '少年向',
    'shoujo': '少女向',
    'seinen': '青年向',
    'josei': '女性向',
    'iyashikei': '治愈',
    'cute girls doing cute things': '轻百',
    'cgdct': '轻百',
    '芳文社': '轻百',
    '萌豚': '萌系',
    'time manipulation': '时间循环',
    'time loop': '时间循环',
    '轮回': '时间循环',
    'time skip': '穿越',
    '时空穿越': '穿越',
    'ensemble cast': '群像',
    '群像剧': '群像',
    "boys' love": '耽美',
    'yaoi': '耽美',
    'shounen ai': '耽美',
    "girls' love": '百合',
    'coming of age': '成长',
    'revenge': '复仇',
    'survival': '生存',
    'battle royale': '生存',
    '大逃杀': '生存',
    'space': '太空',
    'space opera': '太空',
    '宇宙': '太空',
    '星际': '太空',
    'military': '军事',
    'war': '军事',
    'steampunk': '蒸汽朋克',
    'dystopian': '反乌托邦',
    'post-apocalyptic': '末世',
    '废土': '末世',
    '赛博': '赛博朋克',
    'detective': '推理',
    'crime': '推理',
    'police': '推理',
    '本格推理': '推理',
    'mind games': '智斗',
    'gambling': '智斗',
    'politics': '智斗',
    '头脑战': '智斗',
    '心理战': '智斗',
    '博弈': '智斗',
    'parody': '荒诞',
    'surreal comedy': '荒诞',
    'slapstick': '喜剧',
    '沙雕': '喜剧',
    'romantic comedy': '恋爱',
    'love triangle': '恋爱',
    '恋爱喜剧': '恋爱',
    '党争': '恋爱',
    'childhood friends': '青梅竹马',
    'school club': '社团',
    'cute boys doing cute things': '日常',
    '日常系': '日常',
    '露营': '日常',
    'outdoor': '日常',
    'camping': '日常',
    'family life': '家庭',
    'found family': '家庭',
    'parenthood': '家庭',
    'work': '职场',
    'office lady': '职场',
    '社畜': '职场',
    'food': '美食',
    'cooking': '美食',
    '料理': '美食',
    'musical': '音乐',
    'urban fantasy': '都市',
    'super power': '超能力',
    'espers': '超能力',
    'mythology': '奇幻',
    'folklore': '奇幻',
    'cultivation': '玄幻',
    'martial arts': '战斗',
    'swordplay': '战斗',
    'real robot': '机战',
    'super robot': '机战',
    '萝卜': '机战',
    '机甲': '机战',
    'vampire': '吸血鬼',
    'zombie': '僵尸',
    'kemonomimi': '兽耳',
    'tsundere': '傲娇',
    'villainess': '反派',
    'anti-hero': '反派',
    '恶役': '反派',
    '恶役千金': '反派',
    'female protagonist': '大女主',
    'cgi': '3D',
    'full cgi': '3D',
    'stop motion': '定格',
    'cosmic horror': '克苏鲁',
    'denpa': '电波',
    'tragedy': '催泪',
    'philosophy': '致郁',
    '治愈系': '治愈',
    '致郁系': '致郁',
    'virtual world': '网游',
    'video games': '网游',
    'e-sports': '网游',
    'travel': '公路',
    '公路片': '公路',
    '轻改': '小说改',
    '轻小说': '小说改',
    '游改': '游戏改',
    'gal改': '游戏改',
  };

  static Map<String, FacetKey> _buildIndex() {
    final map = <String, FacetKey>{};
    for (final entry in _canonical.entries) {
      for (final (zh, en) in entry.value) {
        final key = FacetKey(entry.key, zh);
        map[zh.toLowerCase()] = key;
        map[en.toLowerCase()] = key;
      }
    }
    return map;
  }

  static Map<String, String> _buildEnLabels() {
    final map = <String, String>{};
    for (final entry in _canonical.values) {
      for (final (zh, en) in entry) {
        map[zh] = en;
      }
    }
    return map;
  }

  /// Resolves a single raw tag string to a canonical [FacetKey], or `null`
  /// when the tag is noisy (years, ratings, country names, user lists).
  static FacetKey? resolve(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized.isEmpty || normalized.length > 36) return null;
    final direct = _index[normalized];
    if (direct != null) return direct;
    final alias = _aliases[normalized];
    if (alias != null) return _index[alias.toLowerCase()];
    return null;
  }

  /// Maps an airing year into a coarse era bucket.
  static FacetKey? eraForYear(int? year) {
    if (year == null || year < 1950 || year > 2100) return null;
    if (year >= 2025) return const FacetKey(FacetKind.era, '2025+');
    if (year >= 2020) return const FacetKey(FacetKind.era, '2020s');
    if (year >= 2010) return const FacetKey(FacetKind.era, '2010s');
    if (year >= 2000) return const FacetKey(FacetKind.era, '2000s');
    return const FacetKey(FacetKind.era, 'classic');
  }

  /// Normalizes a studio name for inclusion as a [FacetKind.studio] facet.
  static FacetKey? studioFacet(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.length < 2 || cleaned.length > 32) return null;
    return FacetKey(FacetKind.studio, cleaned);
  }

  /// Extracts a bounded, prioritized set of canonical facets for an anime item.
  static Set<FacetKey> extract({
    Iterable<String> labels = const [],
    String? format,
    int? year,
    Iterable<String> studios = const [],
    int maxFacets = 10,
  }) {
    final result = <FacetKey>{};
    for (final raw in labels.take(40)) {
      final facet = resolve(raw);
      if (facet != null && result.add(facet) && result.length >= maxFacets) {
        return result;
      }
    }
    if (format != null && result.length < maxFacets) {
      final facet = resolve(format);
      if (facet != null && facet.kind == FacetKind.format) {
        result.add(facet);
      }
    }
    if (result.length < maxFacets) {
      final era = eraForYear(year);
      if (era != null) result.add(era);
    }
    var studioCount = 0;
    for (final raw in studios) {
      if (studioCount >= 2 || result.length >= maxFacets) break;
      final facet = studioFacet(raw);
      if (facet != null && result.add(facet)) studioCount++;
    }
    return result;
  }

  static final RegExp _suffix = RegExp(
    r'\s*(?:[:：—]|\b(?:\d+(?:st|nd|rd|th)\s+)?(?:season|part)\b|\bs\d{1,2}\b|第[一二三四五六七八九十\d]+[季期部]).*$',
    caseSensitive: false,
  );

  static final RegExp _sequel = RegExp(
    r'(?:\b(?:[2-9](?:nd|rd|th)\s+season|season\s*[2-9]|part\s*[2-9]|cour\s*[2-9]|s[2-9]\d?)\b|\b(?:ii|iii|iv|v|vi)\s*$|第[二三四五六七八九十2-9][季期部章篇]|续篇|后篇)',
    caseSensitive: false,
  );

  /// Curated starter facets offered to cold-start viewers so they can awaken
  /// their local taste portrait in a couple of taps.
  static const List<FacetKey> starterFacets = [
    FacetKey(FacetKind.genre, '科幻'),
    FacetKey(FacetKind.genre, '奇幻'),
    FacetKey(FacetKind.genre, '日常'),
    FacetKey(FacetKind.genre, '悬疑'),
    FacetKey(FacetKind.genre, '恋爱'),
    FacetKey(FacetKind.genre, '喜剧'),
    FacetKey(FacetKind.genre, '战斗'),
    FacetKey(FacetKind.mood, '治愈'),
    FacetKey(FacetKind.mood, '热血'),
    FacetKey(FacetKind.setting, '赛博朋克'),
  ];

  /// Five ready-to-use genre bundles for instant cold-start tuning.
  static const List<TastePreset> presets = [
    TastePreset(
      kind: TastePresetKind.cozyEveryday,
      facets: [
        FacetKey(FacetKind.genre, '日常'),
        FacetKey(FacetKind.genre, '喜剧'),
        FacetKey(FacetKind.mood, '治愈'),
      ],
    ),
    TastePreset(
      kind: TastePresetKind.actionHype,
      facets: [
        FacetKey(FacetKind.genre, '战斗'),
        FacetKey(FacetKind.mood, '热血'),
        FacetKey(FacetKind.genre, '冒险'),
      ],
    ),
    TastePreset(
      kind: TastePresetKind.mysteryTwists,
      facets: [
        FacetKey(FacetKind.genre, '悬疑'),
        FacetKey(FacetKind.genre, '推理'),
        FacetKey(FacetKind.genre, '惊悚'),
      ],
    ),
    TastePreset(
      kind: TastePresetKind.sciFiFantasy,
      facets: [
        FacetKey(FacetKind.genre, '科幻'),
        FacetKey(FacetKind.genre, '奇幻'),
        FacetKey(FacetKind.setting, '赛博朋克'),
      ],
    ),
    TastePreset(
      kind: TastePresetKind.youthRomance,
      facets: [
        FacetKey(FacetKind.genre, '恋爱'),
        FacetKey(FacetKind.genre, '校园'),
        FacetKey(FacetKind.theme, '群像'),
      ],
    ),
  ];

  /// Returns `true` when any title in [titles] explicitly denotes a sequel
  /// or later season/part (e.g., `Season 2`, `2nd Season`, `Part 2`, `第二季`,
  /// trailing `II`/`III`), while leaving first seasons and ordinary titles false.
  static bool isLikelySequel(Iterable<String> titles) {
    for (final raw in titles) {
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty && _sequel.hasMatch(trimmed)) return true;
    }
    return false;
  }

  /// Computes a coarse franchise stem to avoid packing multiple seasons into
  /// the same recommendation batch.
  static String familyOf(String title) {
    final name = title.toLowerCase().trim();
    final base = name.replaceFirst(_suffix, '').trim();
    return base.length >= 3 ? base : name;
  }

  static String titleKey(String title) => title.trim().toLowerCase();

  static final RegExp _word = RegExp(r'[a-z]{4,}');
  static const Set<String> _common = {
    'about',
    'after',
    'anime',
    'another',
    'episode',
    'episodes',
    'final',
    'first',
    'from',
    'have',
    'into',
    'movie',
    'part',
    'season',
    'second',
    'series',
    'special',
    'specials',
    'that',
    'their',
    'they',
    'this',
    'what',
    'when',
    'with',
    'your',
  };

  /// Weak fallback tokens for sparse English source cards missing genres.
  static Iterable<String> lexicalTerms(String title) => _word
      .allMatches(title.toLowerCase())
      .map((match) => match[0]!)
      .where((word) => !_common.contains(word))
      .take(6);
}
