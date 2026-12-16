import 'dart:convert' show jsonEncode;

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/area_catalog.dart';

import 'support/area_navigation_fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test('chapter placement follows the JSON and leaves the opening maps unchaptered', () {
    final p = areaNavigationPayload();
    p['acquisitions'].add({
      'id': 'intro:gift',
      'kind': 'pokemon',
      'method': 'gift',
      'areaIds': ['4-1'],
      'speciesId': 1,
      'level': 5,
      'availability': [
        {'requirements': <dynamic>[]},
      ],
    });
    final data = catalogOf(p);
    final catalog = AreaCatalog.fromData(data);
    final intro = catalog.destinations.singleWhere((d) => d.id == '4-1');
    expect(catalog.chapterFor(intro), isNull);
    final pc = catalog.destinations.singleWhere((d) => d.id == '5-4');
    expect(catalog.chapterFor(pc)?.id, 'pre-brock');
    final moon = catalog.destinations.singleWhere((d) => d.id == 'mt-moon');
    expect(catalog.chapterFor(moon)?.cap.title, 'Pre-Mt. Moon Archer');
    expect(catalog.chapterFor(moon)?.cap.stageId, 1);
  });

  test('a hidden anchor transfers its chapter to the next visible zone', () {
    final p = areaNavigationPayload();
    p['acquisitions'].add({
      'id': 'mansion:gift',
      'kind': 'pokemon',
      'method': 'gift',
      'areaIds': ['1-59'],
      'speciesId': 1,
      'level': 5,
      'availability': [
        {'requirements': <dynamic>[]},
      ],
    });
    final catalog = AreaCatalog.fromData(catalogOf(p));
    expect(catalog.destinations.any((d) => d.id == '12-5'), isFalse);
    final mansion = catalog.destinations.singleWhere(
      (d) => d.id == 'pokemon-mansion',
    );
    expect(catalog.chapterFor(mansion)?.id, 'pre-blaine');
  });

  test('intermediate caps preserve grouped zones and all eighteen stages', () {
    final data = areaNavigationFixture();
    final chapters = data.source.areaChapters;
    final stages = {
      for (final c in chapters) ...[
        c['stageId'],
        for (final extra in jsonObjects(c['additionalCaps'])) extra['stageId'],
      ],
    };
    expect(stages, {for (var i = 0; i < 18; i++) i});
    final catalog = AreaCatalog.fromData(data);
    final silph = catalog.destinations.singleWhere((d) => d.id == 'silph-co');
    final chapter = catalog.chapterFor(silph)!;
    expect(chapter.cap.stageId, 6);
    expect(chapter.additionalCaps.single.stageId, 7);
    expect(catalog.destinations.where((d) => d.id == 'silph-co'), hasLength(1));
    final postgame = chapters.singleWhere((c) => c['id'] == 'post-game');
    expect(postgame['beforeAreaId'], '3-12');
  });

  test('titles and anchors are editable without changing game data', () {
    final p = areaNavigationPayload();
    p['areaChapters'][0]['title'] = 'Journey begins';
    p['areaChapters'][0]['beforeAreaId'] = '4-1';
    p['acquisitions'].add({
      'id': 'intro:gift',
      'kind': 'pokemon',
      'method': 'gift',
      'areaIds': ['4-1'],
      'speciesId': 1,
      'level': 5,
      'availability': [
        {'requirements': <dynamic>[]},
      ],
    });
    final data = catalogOf(p);
    final before = jsonEncode(data.source.json);
    final catalog = AreaCatalog.fromData(data);
    expect(
      catalog.chapterFor(catalog.destinations.first)?.cap.title,
      'Journey begins',
    );
    expect(jsonEncode(data.source.json), before);
  });

  test('chapter definitions are required but may be empty', () {
    final missing = areaNavigationPayload()..remove('areaChapters');
    expect(() => catalogOf(missing), throwsFormatException);
    final p = areaNavigationPayload()..['areaChapters'] = <dynamic>[];
    final data = catalogOf(p);
    final catalog = AreaCatalog.fromData(data);
    expect(data.source.areaChapters, isEmpty);
    expect(
      catalog.destinations.every((d) => catalog.chapterFor(d) == null),
      isTrue,
    );
  });

  test('invalid anchors and cap references fail at import', () {
    for (final badStage in [false, true]) {
      final p = areaNavigationPayload();
      if (badStage) {
        p['areaChapters'][0]['stageId'] = 999;
      } else {
        p['areaChapters'][0]['beforeAreaId'] = 'missing';
      }
      expect(() => catalogOf(p), throwsFormatException);
    }
  });
}
