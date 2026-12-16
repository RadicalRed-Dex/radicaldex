import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/dex_data.dart';

import 'catalog_builder.dart';
import 'move_fixture.dart';

/// The payload of the area fixture: the species and moves of the move
/// fixture, three items, two trainers, four level cap stages and six areas.
JsonMap areaPayload() {
  final payload = movePayload();
  payload['areas'] = <dynamic>[];
  payload['areaOrder'] = <dynamic>[];
  payload['acquisitions'] = <dynamic>[];
  addStage(payload, 'Elite-4', 85, 85, id: 16);
  addStage(payload, 'Post-Game', 100, 100);
  payload['items'] = {
    for (final (id, name) in [(1, 'Potion'), (2, 'Ball'), (3, 'Stone')])
      '$id': itemRow(id, name, description: 'ROM item description.'),
  };
  payload['trainers'] = {
    for (final (id, name) in [(1, 'Trainer First'), (2, 'Trainer Second')])
      '$id': trainerRow(id, name),
  };
  void acquisition(String areaId, int stage, JsonMap row) =>
      addRecord(payload, 'acquisitions', {
        'areaIds': [areaId],
        ...row,
        'availability': availableFrom(payload, stage),
      });
  void battle(String areaId, int stage, int trainerId) =>
      addRecord(payload, 'battles', {
        'areaId': areaId,
        'trainerId': trainerId,
        'availability': [
          {
            ...availableFrom(payload, stage).single,
            'opponentTrainerIds': [trainerId],
            'format': 'single',
          },
        ],
      });
  void tutor(String areaId, int moveId) => acquisition(areaId, 0, {
    'kind': 'move',
    'method': 'tutor',
    'moveId': moveId,
  });
  void gift(String areaId, int stage, int speciesId, {int? level = 5}) =>
      acquisition(areaId, stage, {
        'kind': 'pokemon',
        'method': 'gift',
        'speciesId': speciesId,
        'level': ?level,
      });

  addArea(payload, 'route-test', 'Route Test');
  for (final (time, slots) in [
    ('day', [(1, 2, 4), (1, 2, 4), (1, 3, 5), (2, 2, 4), (2, 2, 4)]),
    ('night', [(1, 2, 4)]),
  ]) {
    addRecord(payload, 'encounters', {
      'areaId': 'route-test',
      'method': 'grass',
      'timeOfDay': time,
      'slots': _slots(slots, const [20, 20, 10, 10, 10]),
    });
  }
  addRecord(payload, 'encounters', {
    'areaId': 'route-test',
    'method': 'surf',
    'slots': _slots(const [(1, 2, 4), (1, 2, 4)], const [60, 30]),
  });
  gift('route-test', 17, 3);
  for (final (id, quantity) in [(2, 2), (1, 1)]) {
    acquisition('route-test', 0, {
      'kind': 'item',
      'method': 'ground',
      'itemId': id,
      'quantity': quantity,
    });
  }
  acquisition('route-test', 0, {
    'kind': 'item',
    'method': 'hidden',
    'itemId': 1,
    'quantity': 1,
  });
  for (final id in [1, 3]) {
    acquisition('route-test', 1, {
      'kind': 'item',
      'method': 'shop',
      'itemId': id,
      'price': 100,
      'currency': 'Pokedollar',
      'quantity': 1,
    });
  }
  acquisition('route-test', 17, {
    'kind': 'item',
    'method': 'carePackage',
    'itemId': 3,
    'quantity': 2,
  });
  addRecord(payload, 'raids', {
    'areaId': 'route-test',
    'stars': 1,
    'pokemon': [
      for (final (species, loot) in [
        (1, [1, 2, 2]),
        (2, [1, 2, 2]),
        (3, [3]),
      ])
        {
          'speciesId': species,
          'loot': [
            for (final item in loot)
              {'itemId': item, 'probabilityPercent': 100},
          ],
        },
    ],
  });
  tutor('route-test', 2);
  tutor('route-test', 1);
  battle('route-test', 0, 2);
  battle('route-test', 0, 1);

  addArea(payload, 'league-1', 'Pokemon League');
  battle('league-1', 16, 1);
  addArea(payload, 'league-2', 'Pokemon League');
  battle('league-2', 16, 2);
  addArea(payload, 'only-tutor', 'Only Tutor');
  tutor('only-tutor', 2);
  addArea(payload, 'empty-area', 'Empty Area');
  addArea(payload, 'future-gift', 'Future Gift');
  // No level: the page must not invent one.
  gift('future-gift', 17, 3, level: null);
  return payload;
}

List<JsonMap> _slots(List<(int, int, int)> slots, List<int> percents) => [
  for (final (index, (species, min, max)) in slots.indexed)
    {
      'speciesId': species,
      'minLevel': min,
      'maxLevel': max,
      'probabilityPercent': percents[index],
    },
];

DexData areaFixture() => catalogOf(areaPayload());
