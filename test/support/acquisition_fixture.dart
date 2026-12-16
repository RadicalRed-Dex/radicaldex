import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'fixture.dart';
import 'catalog_builder.dart';

JsonMap acquisitionPayload() {
  final p = sourcePayload();
  p['encounters'] = <JsonMap>[];
  p['battles'] = <JsonMap>[];
  p['acquisitions'] = <JsonMap>[];
  void add(
    String id,
    String kind,
    String method,
    JsonMap fields, {
    List<JsonMap>? availability,
  }) {
    p['acquisitions'].add({
      'id': id,
      'kind': kind,
      'method': method,
      'areaIds': ['4-1'],
      ...fields,
      'availability':
          availability ??
          [
            {'requirements': <JsonMap>[]},
          ],
    });
  }

  final afterBrock = {
    'kind': 'milestone',
    'milestoneId': 'milestone:Brock',
    'completed': true,
  };
  add('fixed', 'pokemon', 'static', {
    'speciesId': 1,
    'level': 70,
    'heldItemId': 2,
  });
  add('trade', 'pokemon', 'trade', {
    'speciesId': 2,
    'requestedSpeciesId': 1,
    'heldItemId': 3,
    'levelRule': 'sameAsOfferedPokemon',
  });
  for (final species in [1, 2]) {
    add(
      'purchase:$species',
      'pokemon',
      'purchase',
      {
        'speciesId': species,
        'level': 5,
        'price': 500,
        'currency': 'Pokedollar',
      },
      availability: [
        {
          'requirements': [
            afterBrock,
            {
              'kind': 'currencyBalance',
              'currency': 'Pokedollar',
              'operator': 'ge',
              'value': 500,
            },
          ],
        },
      ],
    );
  }
  add('ground', 'item', 'ground', {'itemId': 2, 'quantity': 2});
  add('hidden', 'item', 'hidden', {'itemId': 3, 'quantity': 1});
  add('gift', 'item', 'gift', {'itemId': 4, 'quantity': 3});
  add(
    'battle',
    'item',
    'gift',
    {'itemId': 6, 'quantity': 1},
    availability: [
      {
        'requirements': [
          {'kind': 'trainerDefeated', 'trainerId': 414},
        ],
      },
    ],
  );
  add(
    'shop:late',
    'item',
    'shop',
    {'itemId': 2, 'price': 800, 'currency': 'Pokedollar'},
    availability: [
      {
        'requirements': [afterBrock],
      },
    ],
  );
  add('shop:base', 'item', 'shop', {
    'itemId': 2,
    'price': 800,
    'currency': 'Pokedollar',
  });
  add('bp', 'item', 'purchase', {'itemId': 1, 'price': 3, 'currency': 'BP'});
  add(
    'tutor:allowed',
    'move',
    'tutor',
    {'moveId': 34},
    availability: [
      {
        'requirements': [
          afterBrock,
          {
            'kind': 'currencyBalance',
            'currency': 'Pokedollar',
            'operator': 'ge',
            'value': 2500,
          },
        ],
      },
    ],
  );
  add('tutor:banned', 'move', 'tutor', {'moveId': 14});
  add('tutor:restricted', 'move', 'tutor', {'moveId': 92});
  p['species']['46']['tutorMoveIds'].add(92);
  p['raids'] = [
    {
      'id': 'loot:1',
      'areaId': '4-1',
      'stars': 1,
      'pokemon': [
        for (final id in [1, 2])
          {
            'speciesId': id,
            'loot': [
              {'itemId': 2, 'probabilityPercent': 80},
              {'itemId': 197, 'probabilityPercent': 4},
              {'itemId': 197, 'probabilityPercent': 1},
            ],
          },
      ],
    },
  ];
  return p;
}

DexData acquisitionFixture() => catalogOf(acquisitionPayload());
