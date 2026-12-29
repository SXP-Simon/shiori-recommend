import 'package:shiori_recommend/shiori_recommend.dart';
import 'package:test/test.dart';

void main() {
  test('extracts canonical bilingual facets across aliases and metadata', () {
    final facets = AnimeTaxonomy.extract(
      labels: [
        'Action',
        '动作',
        'Slice of Life',
        'Healing',
        '2025年7月',
        'Japan',
        'Light Novel',
        'Isekai',
        'UnknownCustomTag123',
      ],
      format: 'TV_SHORT',
      year: 2025,
      studios: ['  Kyoto   Animation  ', 'A', 'Ufotable', 'ExtraStudio'],
    );

    expect(facets, contains(const FacetKey(FacetKind.genre, '战斗')));
    expect(facets, contains(const FacetKey(FacetKind.genre, '日常')));
    expect(facets, contains(const FacetKey(FacetKind.mood, '治愈')));
    expect(facets, contains(const FacetKey(FacetKind.origin, '小说改')));
    expect(facets, contains(const FacetKey(FacetKind.setting, '异世界')));
    expect(facets, contains(const FacetKey(FacetKind.format, '短片')));
    expect(facets, contains(const FacetKey(FacetKind.era, '2025+')));
    expect(
      facets,
      contains(const FacetKey(FacetKind.studio, 'Kyoto Animation')),
    );
    expect(facets, contains(const FacetKey(FacetKind.studio, 'Ufotable')));
    expect(facets.any((f) => f.id == 'ExtraStudio' || f.id == 'A'), isFalse);

    const sciFi = FacetKey(FacetKind.genre, '科幻');
    expect(sciFi.label(chinese: true), '科幻');
    expect(sciFi.label(chinese: false), 'Sci-Fi');
    expect(sciFi.kindLabel(chinese: true), '题材');
    expect(sciFi.kindLabel(chinese: false), 'Genre');
    expect(FacetKey.tryParse(sciFi.storageKey), sciFi);
    expect(FacetKey.tryParse('invalid'), isNull);
    expect(FacetKey.tryParse('unknown:foo'), isNull);
  });

  test('normalizes franchise stems and sparse lexical fallback terms', () {
    expect(
      AnimeTaxonomy.familyOf('Frieren: Beyond Journey\'s End Season 2'),
      'frieren',
    );
    expect(AnimeTaxonomy.familyOf('夏目友人帐 第七季'), '夏目友人帐');
    expect(
      AnimeTaxonomy.lexicalTerms('The Anime About Magic Train Episode 1'),
      ['magic', 'train'],
    );
  });
}
