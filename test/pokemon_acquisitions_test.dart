import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/services/game_rules.dart';
import 'package:radicaldex/services/pokemon_acquisitions.dart';

import 'support/fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test('Code sources are grouped independently of Pokemon Center maps', () {
    final p = sourcePayload();
    p['acquisitions'] = [
      for (final id in ['a', 'b'])
        {
          'id': 'code:$id',
          'kind': 'pokemon',
          'method': 'mysteryGift',
          'speciesId': 410,
          'areaIds': ['4-1', '4-0'],
          'code': 'Deoxys_Code',
          'level': 85,
          'availability': [
            {
              'requirements': [
                {
                  'kind': 'milestone',
                  'milestoneId': 'milestone:HallOfFame',
                  'completed': true,
                },
              ],
            },
          ],
        },
    ];
    final data = catalogOf(p), sources = PokemonAcquisitions(catalogOf(p));
    expect(sources.codesFor(410), hasLength(1));
    expect(sources.codesFor(410).single.code, 'Deoxys_Code');
    expect(sources.codesFor(410).single.conditions, [
      'After entering the Hall of Fame',
    ]);
    expect(data.whereToFindSpecies(410).values.every((e) => e.isEmpty), isTrue);
  });

  test('mode-gated codes are filtered; an unknown random code is not a guaranteed source', () {
    final p = sourcePayload();
    p['acquisitions'] = [
      {
        'id': 'code:normal',
        'kind': 'pokemon',
        'method': 'codeReward',
        'speciesId': 410,
        'areaIds': ['4-1'],
        'code': 'Default_Only',
        'availability': [
          {
            'requirements': [
              {'kind': 'setting', 'setting': 'hardcore', 'enabled': false},
            ],
          },
        ],
      },
      {
        'id': 'code:generated',
        'kind': 'pokemon',
        'method': 'codeReward',
        'speciesSelection': 'generated',
        'areaIds': ['4-1'],
        'code': 'Random6',
        'availability': [
          {'requirements': <dynamic>[]},
        ],
      },
    ];
    final data = catalogOf(p);
    expect(PokemonAcquisitions(data).codesFor(410).map((c) => c.code), [
      'Default_Only',
    ]);
    expect(
      PokemonAcquisitions(data, mode: GameMode.hardcore).codesFor(410),
      isEmpty,
    );
  });

  test('missing local data never means unavailable without an explicit declaration', () {
    final data = sourceFixture(),
        sources = PokemonAcquisitions(sourceFixture());
    DexSpecies named(int id, String name) =>
        copySpecies(data.species[1]!, id: id, name: name);
    expect(
      sources.emptyLocationMessage(named(90000, 'Unknown source')),
      'No acquisition information provided.',
    );
    expect(
      sources.emptyLocationMessage(named(546, 'Arceus')),
      'Unavailable in this game.',
    );
  });

  test('form, breeding and roaming sources are not mislabeled as absence or evolution', () {
    final p = sourcePayload();
    p['formChanges'] = [
      {
        'speciesId': 1,
        'formSpeciesIds': [2],
        'method': 'interaction',
      },
    ];
    p['breeding'] = [
      {
        'speciesId': 3,
        'parentSpeciesIds': [1, 2],
        'method': 'egg',
      },
    ];
    p['acquisitions'] = [
      {
        'id': 'regional',
        'kind': 'pokemon',
        'method': 'roaming',
        'speciesId': 410,
        'areaIds': <dynamic>[],
        'unlockAreaIds': ['4-1'],
        'roamingRegion': 'Kanto',
        'availability': [
          {'requirements': <dynamic>[]},
        ],
      },
    ];
    final data = catalogOf(p), sources = PokemonAcquisitions(catalogOf(p));
    expect(
      sources.emptyLocationMessage(data.species[2]!),
      'Obtainable by changing form.',
    );
    expect(
      sources.emptyLocationMessage(data.species[3]!),
      'Obtainable through breeding.',
    );
    expect(sources.emptyLocationMessage(data.species[410]!), 'Roams in Kanto.');
  });

  test('blocked evolution is described for this mode without declaring the species absent', () {
    final p = sourcePayload();
    p['formChanges'] = <dynamic>[];
    p['species']['1']['evolutions'] = [
      {
        'targetSpeciesId': 2,
        'method': 'levelUp',
        'availability': [
          {
            'requirements': [
              {'kind': 'setting', 'setting': 'hardcore', 'enabled': false},
            ],
          },
        ],
      },
    ];
    final data = catalogOf(p);
    expect(
      PokemonAcquisitions(data).emptyLocationMessage(data.species[2]!),
      'Obtainable through evolution.',
    );
    expect(
      PokemonAcquisitions(
        data,
        mode: GameMode.hardcore,
      ).emptyLocationMessage(data.species[2]!),
      'Evolution unavailable in this mode.',
    );
  });

  test('wild items retain their per-slot rates and Hardcore restrictions', () {
    final data = sourceFixture();
    final normal = GameRules(data),
        hc = GameRules(data, mode: GameMode.hardcore);
    expect(normal.heldItems(data.species[242]!), [(itemId: 197, rate: 100)]);
    expect(normal.heldItems(data.species[478]!), [(itemId: 703, rate: 50)]);
    expect(hc.heldItems(data.species[478]!), isEmpty);
    expect(hc.heldItems(data.species[310]!), [(itemId: 197, rate: 50)]);
  });

  test('a filtered common slot does not leave an incorrect guaranteed held-item rate', () {
    final p = sourcePayload();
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
      data
          .whereToFindItems(
            197,
            mode: GameMode.hardcore,
          )[DexAreasType.onPokemon]!
          .singleWhere((s) => s.areaName == 'Blissey')
          .rate,
      5,
    );
  });
}
