import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_moves.dart';

import 'ability_fixture.dart';
import 'catalog_builder.dart';

DexMoves testMove(int id, String name, {int type = 0, int split = 0}) =>
    DexMoves(
      id: id,
      name: name,
      power: split == 2 ? 0 : 40,
      type: type,
      accuracy: 100,
      pp: 20,
      secondaryEffectChance: 0,
      priority: 0,
      split: split,
      description: 'ROM description for $name.',
    );

/// Three species that learn move 1 in every way, the moves they learn, two
/// level cap stages and two tutor areas.
JsonMap movePayload() {
  const abilities = [
    [0, 0],
    [4, 0],
    [0, 0],
  ];
  final payload = abilityPayload(
    species: [
      speciesRow(
        1,
        'Alpha Pokemon',
        dexId: 10,
        abilities: abilities,
        levelUpMoves: const [(1, 5), (1, 5), (1, 20)],
        machineIds: const [0, 106, 127, 999],
        tutorMoveIds: const [1, 999],
      ),
      speciesRow(
        2,
        'Beta Pokemon',
        dexId: 1,
        abilities: abilities,
        levelUpMoves: const [(1, 5), (1, 30)],
        machineIds: const [1, 127],
        tutorMoveIds: const [2],
      ),
      speciesRow(
        3,
        'Gamma Pokemon',
        dexId: 20,
        abilities: abilities,
        levelUpMoves: const [(1, 15)],
        eggMoveIds: const [1],
        tutorMoveIds: const [1],
      ),
    ],
  );
  payload['moves'] = {
    '1': moveRow(1, 'Alpha Move'),
    '2': moveRow(2, 'Flame Move', type: 10, category: 1),
    '3': moveRow(3, 'Flame Shield', type: 10, category: 2),
    '165': moveRow(165, 'Struggle', type: 9),
  };
  (payload['types'] as Map)['10'] = typeRow(10, 'Fire', '#FF4422');
  payload['machines'] = {
    '0': {'moveId': 1},
    '1': {'moveId': 2},
    '106': {'moveId': 0},
    '127': {'moveId': 0},
  };
  addStage(payload, 'First Cap', 15, 25);
  addStage(payload, 'Second Cap', 30, 35);
  addArea(payload, 'tutor-house', 'Tutor House');
  addArea(payload, 'route-tutor', 'Route Tutor');
  for (final (areaId, stage, moveId) in [
    ('tutor-house', 0, 1),
    ('tutor-house', 0, 1),
    ('route-tutor', 1, 1),
    ('route-tutor', 1, 2),
  ]) {
    addRecord(payload, 'acquisitions', {
      'kind': 'move',
      'method': 'tutor',
      'areaIds': [areaId],
      'moveId': moveId,
      'availability': availableFrom(payload, stage),
    });
  }
  return payload;
}

DexData moveFixture() => catalogOf(movePayload());
