import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/dex_abilities.dart';
import 'package:radicaldex/services/ability_catalog.dart';

import 'support/ability_fixture.dart';

void main() {
  test('every name has its own entry referencing the shared ability', () {
    final data = abilityFixture();
    final catalog = AbilityCatalog.fromData(data);
    expect(catalog.entries.map((e) => e.name), [
      'Battle Armor',
      'Cursed Body',
      'Hidden Only',
      'Normal Only',
      'Shell Armor',
    ]);
    expect(catalog.entry(4, 0)!.key, (4, 0));
    expect(catalog.entry(4, 1)!.key, (4, 1));
    expect(catalog.entry(4, 0)!.ability, same(catalog.entry(4, 1)!.ability));
    expect(catalog.entry(4, 1)!.name, 'Shell Armor');
    expect(catalog.entry(0, 0), isNull);
  });

  test('search finds alternate names case-insensitively, by name only', () {
    final catalog = AbilityCatalog.fromData(abilityFixture());
    expect(catalog.search('  sHeLl ').single.key, (4, 1));
    expect(catalog.search('armor').length, 2);
    expect(catalog.search('critical'), isEmpty);
    expect(catalog.search('no such ability'), isEmpty);
    expect(catalog.search(null).length, 5);
  });

  test('matches the name index and separates hidden from normal slots', () {
    final catalog = AbilityCatalog.fromData(abilityFixture());
    final battle = catalog.pokemonFor(catalog.entry(4, 0)!);
    final shell = catalog.pokemonFor(catalog.entry(4, 1)!);
    expect(battle.normal.map((s) => s.id), [1]);
    expect(battle.hidden, isEmpty);
    expect(shell.normal.map((s) => s.id), [100, 2]);
    expect(shell.hidden.map((s) => s.id), [1]);
  });

  test(
    'deduplicates normal slots and sorts by dex number, then species id',
    () {
      final data = abilityFixture(
        species: [
          abilitySpecies(900, 2, 'Z', [
            [0, 0],
            [4, 1],
            [4, 1],
          ]),
          abilitySpecies(500, 1, 'A form', [
            [0, 0],
            [4, 1],
            [0, 0],
          ]),
          abilitySpecies(1, 1, 'Z base', [
            [0, 0],
            [4, 1],
            [0, 0],
          ]),
        ],
      );
      final catalog = AbilityCatalog.fromData(data);
      expect(catalog.pokemonFor(catalog.entry(4, 1)!).normal.map((s) => s.id), [
        1,
        500,
        900,
      ]);
    },
  );

  test(
    'retains names without Pokemon and handles single-section abilities',
    () {
      final catalog = AbilityCatalog.fromData(abilityFixture());
      expect(catalog.pokemonFor(catalog.entry(7, 0)!).isEmpty, isTrue);
      final normal = catalog.pokemonFor(catalog.entry(5, 0)!);
      final hidden = catalog.pokemonFor(catalog.entry(6, 0)!);
      expect(normal.normal.single.id, 3);
      expect(normal.hidden, isEmpty);
      expect(hidden.normal, isEmpty);
      expect(hidden.hidden.single.id, 3);
    },
  );

  test('derives the name count dynamically', () {
    final data = abilityFixture();
    data.abilities[200] = DexAbilities(
      id: 200,
      names: List.generate(12, (i) => 'Alias $i'),
      description: 'Shared description.',
    );
    final catalog = AbilityCatalog.fromData(data);
    expect(catalog.entries.length, 17);
    expect(catalog.search('Alias 11').single.key, (200, 11));
    expect(AbilityCatalog.fromData(data), same(catalog));
    expect(AbilityCatalog.fromData(abilityFixture()), isNot(same(catalog)));
  });
}
