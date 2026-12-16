import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'fixture.dart';

import 'package:radicaldex/models/stat.dart';

import 'catalog_builder.dart';

JsonMap previewPokemon(int speciesId, JsonMap level) => {
  'speciesId': speciesId,
  'level': level,
  'natureId': 0,
  'moveIds': <int>[],
  'abilitySelection': 'normalFirst',
  'ivs': {for (final stat in statNames) stat: 31},
  'evs': {for (final stat in statNames) stat: 0},
};

JsonMap previewTeam(List<JsonMap> pokemon, {bool hardcore = false}) => {
  'availability': [
    {
      'requirements': [
        {'kind': 'setting', 'setting': 'hardcore', 'enabled': hardcore},
      ],
    },
  ],
  'pokemon': pokemon,
};

JsonMap areaTrainerPayload() {
  final payload = sourcePayload();
  final team = <JsonMap>[
    previewPokemon(1, {'kind': 'fixed', 'value': 42}),
    previewPokemon(2, {'kind': 'levelCap', 'adjustment': -1}),
    previewPokemon(3, {'kind': 'levelCap', 'adjustment': 0}),
    previewPokemon(1, {'kind': 'variable'}),
    previewPokemon(2, {'kind': 'fixed', 'value': 250}),
    previewPokemon(3, {
      'kind': 'fixed',
      'value': 59,
      'calculationIncomplete': true,
    }),
  ];
  payload['assets']['trainers']['0'] = payload['assets']['pokemon']['1'];
  for (final (id, name) in [
    (8001, 'Ace Trainer Alice'),
    (8002, 'Bob'),
    (8003, 'Brendan'),
  ]) {
    payload['trainers']['$id'] = {
      'id': id,
      'name': name,
      'displayName': name,
      'className': 'Ace Trainer',
      'classId': 9,
      'spriteId': 0,
      'teams': [
        previewTeam(
          id == 8001
              ? team
              : [
                  previewPokemon(1, {'kind': 'fixed', 'value': 25}),
                ],
        ),
        previewTeam([
          previewPokemon(3, {'kind': 'fixed', 'value': 44}),
        ], hardcore: true),
      ],
    };
  }
  payload['battles'] = <JsonMap>[
    {
      'id': 'preview:single',
      'areaId': '4-1',
      'trainerId': 8001,
      'availability': [
        {
          'requirements': [
            {
              'kind': 'milestone',
              'milestoneId': 'milestone:Brock',
              'completed': true,
            },
          ],
          'opponentTrainerIds': [8001],
          'format': 'single',
        },
      ],
    },
    {
      'id': 'preview:double',
      'areaId': '4-1',
      'trainerId': 8001,
      'availability': [
        {
          'requirements': [
            {
              'kind': 'itemQuantity',
              'itemId': 1,
              'quantity': 1,
              'operator': 'ge',
            },
          ],
          'opponentTrainerIds': [8001, 8002],
          'partnerTrainerId': 8003,
          'format': 'double',
        },
      ],
    },
  ];
  return payload;
}

DexData areaTrainerFixture() => catalogOf(areaTrainerPayload());

/// Deliberately interleaved source order reproduces the Oak/rival regression.
JsonMap areaTrainerStoryPayload() {
  final payload = areaTrainerPayload();
  for (final id in [8010, 8011, 8012, 8020, 8021, 8022]) {
    payload['trainers']['$id'] = {
      ...jsonObject(payload['trainers']['8002']),
      'id': id,
      'name': 'Terry',
      'displayName': 'Rival Terry',
      'className': 'Rival',
    };
  }
  JsonMap battle(
    String key,
    int trainerId,
    List<JsonMap> requirements, {
    String area = '4-1',
    String? next,
  }) => {
    'id': key,
    'areaId': area,
    'trainerId': trainerId,
    'nextBattleId': ?next,
    'availability': [
      {
        'requirements': requirements,
        'opponentTrainerIds': [trainerId],
        'format': 'single',
      },
    ],
  };
  payload['battles'] = [
    battle('lab:water', 8010, [
      {
        'kind': 'starterType',
        'typeIds': [11],
      },
    ]),
    battle('lab:oak1', 8001, [
      {'kind': 'itemQuantity', 'itemId': 267, 'quantity': 1, 'operator': 'ge'},
    ], next: 'lab:oak2'),
    battle('lab:grass', 8011, [
      {
        'kind': 'starterType',
        'typeIds': [12],
      },
    ]),
    battle('lab:oak2', 8002, [
      {'kind': 'itemQuantity', 'itemId': 267, 'quantity': 1, 'operator': 'ge'},
    ]),
    battle('lab:fire', 8012, [
      {
        'kind': 'starterType',
        'typeIds': [10],
      },
    ]),
    for (var i = 0; i < 3; i++) ...[
      battle('route22:late:$i', 8020 + i, [
        {
          'kind': 'starterType',
          'typeIds': [10 + i],
        },
        {
          'kind': 'storyPhase',
          'storyId': 'route22Rival',
          'phase': 'secondEncounter',
        },
        {
          'kind': 'milestone',
          'milestoneId': 'milestone:Clair',
          'completed': true,
        },
      ], area: '3-41'),
      battle('route22:first:$i', 8010 + i, [
        {
          'kind': 'starterType',
          'typeIds': [10 + i],
        },
        {
          'kind': 'storyPhase',
          'storyId': 'route22Rival',
          'phase': 'firstEncounter',
        },
      ], area: '3-41'),
    ],
  ];
  return payload;
}
