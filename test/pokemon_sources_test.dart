import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/evolution_catalog.dart';
import 'package:radicaldex/services/game_rules.dart';
import 'package:radicaldex/services/pokemon_acquisitions.dart';
import 'package:radicaldex/services/move_catalog.dart';

import 'support/pokemon_sources_fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test(
    'native item rules and duplicated evolution rows yield one evolution',
    () {
      final p = pokemonSourcesPayload();
      p['species']['64']['evolutions'].add(<String, dynamic>{
        ...p['species']['64']['evolutions'].first as JsonMap,
      });
      final data = catalogOf(p);
      expect(
        data.species[64]!.evolutions.map((e) => e.rules.single['itemId']),
        [87],
      );
      expect(
        data.species[95]!.evolutions
            .singleWhere((e) => e.pokemonId == 208)
            .rules
            .single['itemId'],
        199,
      );
    },
  );
  test(
    'held items follow slot restrictions and a rare slot remains 5 percent',
    () {
      final p = pokemonSourcesPayload();
      p['species']['242']['wildHeldItems'] = [
        {
          'slot': 0,
          'itemId': 197,
          'availability': [
            {
              'requirements': [
                {'kind': 'setting', 'setting': 'hardcore', 'enabled': false},
              ],
            },
          ],
        },
        {
          'slot': 1,
          'itemId': 197,
          'availability': [
            {'requirements': <dynamic>[]},
          ],
        },
      ];
      final data = catalogOf(p);
      expect(GameRules(data).heldItems(data.species[242]!), [
        (itemId: 197, rate: 100),
      ]);
      expect(
        GameRules(data, mode: GameMode.hardcore).heldItems(data.species[242]!),
        [(itemId: 197, rate: 5)],
      );
      expect(
        GameRules(data, mode: GameMode.hardcore).heldItems(data.species[478]!),
        isEmpty,
      );
    },
  );
  test('code sources deduplicate centers and retain explicit moves', () {
    final p = pokemonSourcesPayload();
    final row = (p['acquisitions'] as List).firstWhere(
      (r) => r['speciesId'] == 410,
    );
    p['acquisitions'].add({...row as Map, 'id': 'second-center'});
    final sources = PokemonAcquisitions(catalogOf(p));
    expect(sources.codesFor(410), hasLength(1));
    expect(sources.codesFor(410).single.moves, contains('Mystical Power'));
  });
  test('held-item battle forms are described by their catalog trigger', () {
    final p = pokemonSourcesPayload();
    for (final row in p['formChanges'] as List) {
      if (row['speciesId'] == 1182) row['trigger'] = {'kind': 'heldItem'};
    }
    final data = catalogOf(p);
    expect(
      EvolutionCatalog(data).caption(1206),
      'During Battle\nHolding ${data.items[746]!.name}',
    );
  });
  test(
    'fusion partners and remaining forms preserve their actual conditions',
    () {
      final data = pokemonSourcesFixture(),
          c = EvolutionCatalog(pokemonSourcesFixture());
      expect(c.caption(752), 'DNA Splicers\n(with Zekrom)');
      expect(c.caption(753), 'DNA Splicers\n(with Reshiram)');
      expect(c.caption(1079), 'Necrozmizer\n(with Solgaleo)');
      expect(c.caption(757), 'Learn Secret Sword');
      expect(c.caption(1043), contains('or Interact in Saffron City'));
      expect(c.caption(1040), 'Interact in ${data.source.areaName('6-1')}');
      expect(c.caption(1206), isNull);
      expect(c.caption(1293), 'During Battle\nWith Schooling (Lv. 29+)');
      // Battle forms such as Ultra Necrozma revert after the battle.
      expect(c.reversible(1081), isTrue);
      expect(c.reversible(752), isTrue);
      expect(data.species[958]!.evolutions.map((e) => e.pokemonId), [
        1043,
        1044,
        1045,
      ]);
    },
  );
  test('shared variant locations do not change species abilities or duplicate slots', () {
    final data = pokemonSourcesFixture();
    Object signature(int id) => data
        .whereToFindSpecies(id)
        .map(
          (k, rows) => MapEntry(k, [
            for (final r in rows)
              [
                r.areaName,
                r.pokemons?.map((p) => [p.minLevel, p.maxLevel]).toList(),
                r.pokemonIds,
              ],
          ]),
        );
    for (final pair in [
      (645, 704),
      (646, 705),
      (502, 744),
      (503, 745),
      (776, 831),
      (201, 413),
      (201, 439),
    ]) {
      expect(signature(pair.$1), signature(pair.$2));
    }
    expect(
      data.species[776]!.abilities.map((a) => a.abilityId).toList(),
      isNot(data.species[831]!.abilities.map((a) => a.abilityId).toList()),
    );
    expect(
      PokemonAcquisitions(data).emptyLocationMessage(data.species[703]!),
      'Obtainable through evolution.',
    );
  });
  test('unavailable forms and parent/pool links remain distinct', () {
    final data = pokemonSourcesFixture(),
        s = PokemonAcquisitions(pokemonSourcesFixture());
    expect(
      s.emptyLocationMessage(data.species[851]!),
      'Unavailable in this game.',
    );
    expect(
      s.emptyLocationMessage(data.species[1073]!),
      'Unavailable in this game.',
    );
    expect(s.breedingParentsFor(542).map((p) => p.id), [543]);
    expect(s.eggPoolsFor(1).map((p) => p.name), contains('Pewter Wonder Egg'));
  });
  test('Chillet is a Furret trade without an invented level or held item', () {
    final data = pokemonSourcesFixture();
    final rows = AreaCatalog.fromData(data).entries
        .expand((e) => e.pokemon)
        .expand((e) => e.encounters)
        .where((e) => e.species.id == 1375);
    expect(rows, hasLength(1));
    expect(rows.single.requestedSpecies?.id, 162);
    expect(rows.single.fixedLevel, isNull);
    expect(
      data.whereToFindSpecies(1375)[DexAreasType.fixedTrade]!.single.areaName,
      'Pewter City',
    );
  });
  test(
    'gift moves lead Level and code-held items remain acquisition sources',
    () {
      final data = pokemonSourcesFixture();
      final moves = MoveCatalog.fromData(data)
          .movesFor(data.species[127]!, MoveLearnMethod.level);
      expect(moves.first.prefix, 'Gift');
      expect(moves.first.move.name, 'Extreme Speed');
      expect(
        data
            .whereToFindItems(746)[DexAreasType.itemStandard]!
            .any((r) => r.areaName == 'Code · Eternatus'),
        isTrue,
      );
    },
  );
  test('invalid and cyclic source aliases fail before import', () {
    final p = pokemonSourcesPayload();
    p['species']['703']['encounterSpeciesId'] = 999999;
    expect(() => catalogOf(p), throwsFormatException);
    final cycle = pokemonSourcesPayload();
    cycle['species']['574']['encounterSpeciesId'] = 703;
    expect(() => catalogOf(cycle), throwsFormatException);
  });
}
