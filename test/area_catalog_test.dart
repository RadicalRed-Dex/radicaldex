import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/services/area_catalog.dart';

import 'support/area_fixture.dart';

void main() {
  test('JSON order and duplicate names remain independently addressable', () {
    final catalog = AreaCatalog.fromData(areaFixture());
    expect(catalog.entries.map((e) => e.area.name), [
      'Route Test',
      'Pokemon League',
      'Pokemon League',
      'Only Tutor',
      'Empty Area',
      'Future Gift',
    ]);
    expect(catalog.search(' LEAGUE ').map((e) => e.index), [1, 2]);
    expect(AreaCatalog.uniqueAreaIndex(catalog.data, 'Pokemon League'), isNull);
    expect(AreaCatalog.uniqueAreaIndex(catalog.data, 'Route Test'), 0);
  });

  test('only equal species AND level ranges merge within a capture method', () {
    final entry = AreaCatalog.fromData(areaFixture()).entries.first;
    final day = entry.pokemon.first.encounters;
    expect(day.map((e) => (e.species.id, e.minLevel, e.maxLevel, e.rate)), [
      (1, 2, 4, 40),
      (1, 3, 5, 10),
      (2, 2, 4, 20),
    ]);
    expect(entry.pokemon.first.label, 'Walking (Day)');
    expect(
      entry.pokemon.first.subtitle,
      'Walking in route, grass, cave during the day...',
    );
    expect(entry.pokemon[1].label, 'Walking (Night)');
    expect(
      entry.pokemon[1].subtitle,
      'Walking in route, grass, cave during the night...',
    );
    expect(entry.pokemon[1].encounters.single.rate, 20);
    expect(entry.pokemon[2].label, 'Surfing');
    expect(entry.pokemon[2].encounters.single.rate, 90);
  });

  test('counters deduplicate content and include future content and tutor slot zero', () {
    final entry = AreaCatalog.fromData(areaFixture()).entries.first;
    expect(entry.pokemonCount, 3);
    expect(entry.itemCount, 3);
    expect(entry.tutorCount, 2);
    expect(entry.tutors.map((e) => e.move.id), [2, 1]);
    expect(entry.trainers.map((e) => e.trainer.id), [2, 1]);
    expect(entry.sections, AreaSection.values);
    final gift = entry.pokemon.last;
    expect(gift.label, 'Gift');
    expect(gift.cap, 17);
    expect(gift.encounters.single.species.id, 3);
  });

  test('item quantities retain category and source order without adding alternative raids', () {
    final entry = AreaCatalog.fromData(areaFixture()).entries.first;
    expect(entry.items.map((g) => g.label), [
      'On ground',
      'Hidden',
      'Shop',
      'Raid Dens (1-star)',
      'Raid Dens (1-star)',
    ]);
    expect(entry.items.first.items.map((e) => (e.item.id, e.quantity)), [
      (2, 2),
      (1, 1),
    ]);
    final raids = entry.items.where((g) => g.label.startsWith('Raid')).toList();
    expect(raids.first.bosses.map((s) => s.id), [1, 2]);
    expect(raids.first.items.map((e) => (e.item.id, e.quantity)), [
      (1, 1),
      (2, 1),
    ]);
    expect(raids.last.bosses.single.id, 3);
  });

  test('special acquisitions have no invented levels or probabilities', () {
    final entry = AreaCatalog.fromData(areaFixture()).entries.first;
    for (final group in entry.pokemon.where(
      (g) => g.label == 'Gift' || g.label.startsWith('Raid'),
    )) {
      for (final e in group.encounters) {
        expect(e.minLevel, isNull);
        expect(e.maxLevel, isNull);
        expect(e.rate, isNull);
      }
    }
  });

  test(
    'empty buttons disappear and the first available section can be Tutors',
    () {
      final entries = AreaCatalog.fromData(areaFixture()).entries;
      expect(entries[3].sections, [AreaSection.tutors]);
      expect(entries[4].sections, isEmpty);
      expect(entries[4].pokemonCount, 0);
    },
  );

  test(
    'After names refer to the previous boss, with no marker at the start',
    () {
      final catalog = AreaCatalog.fromData(areaFixture());
      expect(catalog.unlockAfter(0), isNull);
      expect(catalog.unlockAfter(1), 'First Cap');
      expect(catalog.unlockAfter(17), 'Elite-4');
      expect(catalog.unlockAfter(999), isNull);
    },
  );
}
