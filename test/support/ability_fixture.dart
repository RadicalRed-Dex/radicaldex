import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/dex_data.dart';

import 'catalog_builder.dart';

/// A species row with the given ability slots, as `[abilityId, nameIndex]`.
JsonMap abilitySpecies(
  int id,
  int dexId,
  String name,
  List<List<int>> abilities,
) => speciesRow(id, name, dexId: dexId, abilities: abilities);

/// The payload of the ability fixture, with [species] or four default
/// species.
JsonMap abilityPayload({List<JsonMap>? species}) {
  final payload = emptyPayload();
  for (final row
      in species ??
          [
            abilitySpecies(2, 20, 'Late Shell', [
              [0, 0],
              [4, 1],
              [4, 1],
            ]),
            abilitySpecies(1, 10, 'Battle And Hidden Shell', [
              [4, 1],
              [4, 0],
              [0, 0],
            ]),
            abilitySpecies(100, 1, 'Early Shell', [
              [0, 0],
              [4, 1],
              [0, 0],
            ]),
            abilitySpecies(3, 30, 'Single Sections', [
              [6, 0],
              [5, 0],
              [0, 0],
            ]),
          ]) {
    addSpecies(payload, row);
  }
  payload['abilities'] = {
    '4': {
      'id': 4,
      'names': ['Battle Armor', 'Shell Armor'],
      'description': 'Blocks critical hits.',
    },
    '5': {
      'id': 5,
      'names': ['Normal Only'],
      'description': 'Normal test.',
    },
    '6': {
      'id': 6,
      'names': ['Hidden Only'],
      'description': 'Hidden test.',
    },
    '7': {
      'id': 7,
      'names': ['Cursed Body'],
      'description': 'Unused test.',
    },
  };
  return payload;
}

DexData abilityFixture({List<JsonMap>? species}) =>
    catalogOf(abilityPayload(species: species));
