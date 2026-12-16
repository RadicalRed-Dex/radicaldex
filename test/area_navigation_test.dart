import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/area_trainers.dart';

import 'support/area_navigation_fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test('group counts sum sub-zones, empty areas hide and raw indices remain stable', () {
    final data = areaNavigationFixture();
    final catalog = AreaCatalog.fromData(data);
    final moon = catalog.destinations.singleWhere((g) => g.id == 'mt-moon');
    expect(moon.name, 'Mt. Moon');
    expect(moon.areas.map((e) => e.area.id), ['1-1', '1-2']);
    expect(
      moon.pokemonCount,
      3,
      reason: 'Counts sum the floors, including a species present on both.',
    );
    expect(moon.areas.map(moon.labelFor), ['1F', 'B1F']);
    expect(catalog.entries, hasLength(data.areas.length));
    expect(catalog.searchDestinations('Moon'), [moon]);
    expect(catalog.searchDestinations('Mt. Moon B1F'), [moon]);
    expect(
      catalog.destinations.any((g) => g.areas.any((a) => a.area.id == '6-5')),
      isFalse,
    );
    final before = data.areas.indexWhere((a) => a.id == '1-2');
    expect(catalog.destinationForIndex(before), same(moon));
  });

  test('normal gifts survive while code Pokemon and care packages stay out of Areas', () {
    final data = areaNavigationFixture();
    final catalog = AreaCatalog.fromData(data);
    final pc = catalog.entries.singleWhere((e) => e.area.id == '5-4');
    expect(pc.pokemon.single.encounters.map((p) => p.species.id), [2]);
    expect(data.source.acquisitions.any((a) => a.id == 'nav:pc:code'), isTrue);
    expect(
      catalog.entries.singleWhere((e) => e.area.id == '1-3').sections,
      isEmpty,
    );
  });

  test('shop stock is additive and sorted, gift quantities follow the selected mode', () {
    final data = areaNavigationFixture();
    AreaEntry entry({bool hc = false}) => AreaCatalog.fromData(
      data,
      mode: GameMode.of(hardcore: hc),
    ).entries.singleWhere((e) => e.area.id == '1-1');
    final shops = entry().items.where((g) => g.label == 'Shop').toList();
    expect(shops.map((g) => g.cap), [0, 1, 3]);
    expect(shops.expand((g) => g.items).map((e) => e.item.id), [1, 2, 3]);
    expect(shops.expand((g) => g.items).every((e) => e.quantity == 1), isTrue);
    expect(
      entry().items.singleWhere((g) => g.label == 'Gift').items.single.quantity,
      2,
    );
    expect(
      entry(hc: true).items
          .singleWhere((g) => g.label == 'Gift')
          .items
          .single
          .quantity,
      5,
    );
    expect(
      entry().items.singleWhere((g) => g.label == 'Gift').items.single.quantity,
      2,
    );
    final options = AreaCatalog.fromData(data).entries
        .singleWhere((e) => e.area.id == '1-2')
        .items
        .single
        .items
        .single;
    expect(options.quantityText, '×1 / ×4');
  });

  test(
    'trainers without conditions precede item and progression conditions',
    () {
      final data = areaNavigationFixture();
      final groups = AreaTrainerCatalog(data).groupsForArea(
        data.areas.singleWhere((a) => a.id == '1-1'),
        mode: GameMode.normal,
      );
      expect(groups.first.conditions, isEmpty);
      expect(groups.map((g) => g.battles.single.trainers.single.id), [
        8001,
        8002,
        8003,
      ]);
    },
  );

  test('gender characters force text presentation and remain idempotent', () {
    expect(areaTrainerName('Swimmer♂ Luis'), 'Swimmer♂\uFE0E Luis');
    expect(areaTrainerName('Swimmer♀\uFE0F Nora'), 'Swimmer♀\uFE0E Nora');
    expect(
      areaTrainerName(areaTrainerName('Swimmer♂ Luis')),
      'Swimmer♂\uFE0E Luis',
    );
  });

  test('identical Mt Ember interiors have one selector and one count', () {
    final data = areaNavigationFixture();
    final catalog = AreaCatalog.fromData(data);
    final ember = catalog.destinations.singleWhere((g) => g.id == 'mt-ember');
    expect(ember.areas.map((a) => a.area.id), ['1-98']);
    expect(ember.pokemonCount, 1);
    for (final id in ['1-99', '1-100']) {
      expect(
        catalog.destinationForIndex(data.areas.indexWhere((a) => a.id == id)),
        same(ember),
      );
    }
  });

  test('invalid short labels and cyclic aliases fail at import', () {
    for (final alias in [false, true]) {
      final p = areaNavigationPayload();
      if (alias) {
        p['areaGroups'][0]['areaAliases'] = {'6-0': '6-1', '6-1': '6-0'};
      } else {
        p['areaGroups'][0]['areaLabels'] = {'missing': 'Invalid'};
      }
      expect(() => catalogOf(p), throwsFormatException);
    }
  });
}
