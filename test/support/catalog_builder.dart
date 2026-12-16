// Builders of data.json payloads for the tests. Each fixture describes its
// catalog in the data.json format, with its images as PNG data URLs, then
// reads it with catalogOf, which packs the images like the exporter does.
// ignore_for_file: public_member_api_docs

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/sprite_pack.dart';
import 'package:radicaldex/services/catalog_importer.dart';

/// A valid catalog with no records, apart from the Normal type and the three
/// damage categories.
JsonMap emptyPayload() => withRequiredSections({
  'schemaVersion': CatalogSource.schemaVersion,
  'romVersion': '4.1',
  'species': <String, dynamic>{},
  'moves': <String, dynamic>{},
  'items': <String, dynamic>{},
  'abilities': <String, dynamic>{},
  'types': {'0': typeRow(0, 'Normal', '#AAAA99')},
  'natures': <String, dynamic>{},
  'eggGroups': <String, dynamic>{},
  'damageCategories': {'0': 'Physical', '1': 'Special', '2': 'Status'},
  'machines': <String, dynamic>{},
  'trainers': <String, dynamic>{},
  'codes': <String, dynamic>{},
  'assets': {
    for (final kind in ['pokemon', 'shinyPokemon', 'items', 'trainers', 'npcs'])
      kind: <String, dynamic>{},
  },
  'progression': {'stages': <dynamic>[], 'milestones': <dynamic>[]},
  'raidRules': {'hallOfFameBadges': 9, 'tiers': <dynamic>[]},
  'areas': <dynamic>[],
  'areaOrder': <dynamic>[],
  'areaGroups': <dynamic>[],
  'acquisitions': <dynamic>[],
  'encounters': <dynamic>[],
  'raids': <dynamic>[],
  'battles': <dynamic>[],
  'formChanges': <dynamic>[],
});

JsonMap typeRow(int id, String name, String color) => {
  'id': id,
  'name': name,
  'color': color,
  'effectiveness': <String, dynamic>{},
};

/// A species row. [abilities] lists `[abilityId, nameIndex]` by slot, as the
/// ROM stores them; an ability ID of 0 leaves the slot empty.
JsonMap speciesRow(
  int id,
  String name, {
  int dexId = 0,
  List<List<int>> abilities = const [],
  List<int> types = const [0],
  List<(int, int)> levelUpMoves = const [],
  List<int> machineIds = const [],
  List<int> tutorMoveIds = const [],
  List<int> eggMoveIds = const [],
  int? ancestor,
  List<JsonMap> evolutions = const [],
}) => {
  'id': id,
  'name': name,
  'dexId': dexId,
  'stats': {
    'hp': 45,
    'attack': 49,
    'defense': 49,
    'speed': 45,
    'specialAttack': 65,
    'specialDefense': 65,
  },
  'typeIds': types,
  'evYield': {
    'hp': 0,
    'attack': 0,
    'defense': 0,
    'speed': 0,
    'specialAttack': 1,
    'specialDefense': 0,
  },
  'eggGroupIds': [0],
  'catchRate': 45,
  'baseXp': 64,
  'baseHappiness': 50,
  'gender': {'kind': 'mixed', 'femalePercent': 12.5},
  'growthRate': 'mediumSlow',
  'ancestorSpeciesId': ancestor ?? id,
  'eggCycles': 20,
  'abilities': [
    for (final (slot, pair) in abilities.indexed)
      if (pair[0] != 0)
        {
          'slot': slot,
          'abilityId': pair[0],
          if (pair.length > 1 && pair[1] != 0) 'nameIndex': pair[1],
        },
  ],
  'levelUpMoves': [
    for (final (moveId, level) in levelUpMoves)
      {'moveId': moveId, 'level': level},
  ],
  'machineIds': machineIds,
  'tutorMoveIds': tutorMoveIds,
  'eggMoveIds': eggMoveIds,
  'evolutions': evolutions,
  'wildHeldItems': <dynamic>[],
  'pokedex': {'category': '$name category'},
};

JsonMap moveRow(
  int id,
  String name, {
  int type = 0,
  int category = 0,
  int? power,
}) => {
  'id': id,
  'name': name,
  'description': 'ROM description for $name.',
  'power': power ?? (category == 2 ? 0 : 40),
  'accuracy': 100,
  'pp': 20,
  'priority': 0,
  'secondaryEffectChance': 0,
  'typeId': type,
  'categoryId': category,
};

JsonMap itemRow(int id, String name, {String description = ''}) => {
  'id': id,
  'name': name,
  'description': description,
};

/// Adds a species row to [payload].
void addSpecies(JsonMap payload, JsonMap row) =>
    (payload['species'] as Map)['${row['id']}'] = row;

/// Adds a level cap stage, kept in ID order. Every stage but the first is
/// entered by the milestone `milestone:stage-<id>`, named after the previous
/// stage as in the export. [id] defaults to the next free ID.
void addStage(
  JsonMap payload,
  String label,
  int normal,
  int hardcore, {
  int? id,
}) {
  final progression = payload['progression'] as Map;
  final stages = progression['stages'] as List;
  final stageId = id ?? (stages.isEmpty ? 0 : (stages.last['id'] as int) + 1);
  stages
    ..add(<String, dynamic>{
      'id': stageId,
      'label': label,
      'levels': {'normal': normal, 'hardcore': hardcore},
    })
    ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
  final milestones = progression['milestones'] as List..clear();
  for (var i = 0; i < stages.length; i++) {
    final stage = stages[i] as Map;
    if (i == 0) {
      stage['enteredByMilestoneId'] = null;
      continue;
    }
    final previous = stages[i - 1] as Map;
    stage['enteredByMilestoneId'] = 'milestone:stage-${stage['id']}';
    milestones.add({
      'id': 'milestone:stage-${stage['id']}',
      'label': previous['label'],
      'beforeStageId': previous['id'],
      'afterStageId': stage['id'],
    });
  }
}

/// The availability of a record from level cap stage [stage] onwards.
List<JsonMap> availableFrom(JsonMap payload, int stage) => [
  {
    'requirements': [
      for (final milestone in payload['progression']['milestones'] as List)
        if (milestone['afterStageId'] == stage)
          {
            'kind': 'milestone',
            'milestoneId': milestone['id'],
            'completed': true,
          },
    ],
  },
];

/// Adds an area at the end of the area order.
void addArea(JsonMap payload, String id, String name) {
  (payload['areas'] as List).add({'id': id, 'name': name});
  (payload['areaOrder'] as List).add(id);
}

/// Adds [row] to the collection [key] (such as `acquisitions`), with an ID.
JsonMap addRecord(JsonMap payload, String key, JsonMap row) {
  final rows = payload[key] as List;
  final record = {'id': '$key:${rows.length}', ...row};
  rows.add(record);
  return record;
}

/// A copy of [species] with another [id], [name] and ancestor.
DexSpecies copySpecies(DexSpecies species, {int? id, String? name}) =>
    DexSpecies(
      id: id ?? species.id,
      name: name ?? species.name,
      stats: species.stats,
      type: species.type,
      abilities: species.abilities,
      eggGroup: species.eggGroup,
      levelupMoves: List.of(species.levelupMoves),
      evolutions: List.of(species.evolutions),
      tmMoves: List.of(species.tmMoves),
      tutorMoves: List.of(species.tutorMoves),
      dexID: species.dexID,
      ancestor: id ?? species.ancestor,
      eggMoves: List.of(species.eggMoves),
      catchRate: species.catchRate,
      baseXp: species.baseXp,
      step2Hatch: species.step2Hatch,
      baseHappiness: species.baseHappiness,
      evs: species.evs,
    );

/// A trainer row with one team of a level 5 [speciesId].
JsonMap trainerRow(int id, String name, {int speciesId = 1}) => {
  'id': id,
  'name': name,
  'displayName': name,
  'className': 'Trainer',
  'teams': [
    {
      'pokemon': [
        {
          'speciesId': speciesId,
          'level': {'kind': 'fixed', 'value': 5},
          'moveIds': <dynamic>[],
          'ivs': _stats(31),
          'evs': _stats(0),
        },
      ],
    },
  ],
};

JsonMap _stats(int value) => {
  for (final stat in [
    'hp',
    'attack',
    'defense',
    'speed',
    'specialAttack',
    'specialDefense',
  ])
    stat: value,
};

/// Completes [payload], a fixture cut from an older data.json, with the
/// sections that the catalog now requires: publication number, Hardcore
/// restrictions, Trainer Dex, chapters, sprite colors and held items.
/// Sections already present are kept, so it can be called again after a
/// fixture adds sprites or species.
JsonMap withRequiredSections(JsonMap payload) {
  payload.putIfAbsent('catalogVersion', () => 1);
  payload.putIfAbsent(
    'restrictions',
    () => {
      'abilities': {
        'replacements': <String, dynamic>{},
        'speciesOverrides': <String, dynamic>{},
      },
      'moveLearning': {
        'bannedMoveIds': <dynamic>[],
        'restrictedMoveRules': <dynamic>[],
      },
    },
  );
  payload.putIfAbsent('trainerDex', () => {'entries': <dynamic>[]});
  payload.putIfAbsent('areaChapters', () => <dynamic>[]);
  // Older subsets keep the Battle Simulator without its area, which the app
  // used to ignore. The catalog now refuses it.
  final simulator = payload['battleSimulator'];
  if (simulator is Map &&
      !(payload['areas'] as List).any((a) => a['id'] == simulator['areaId'])) {
    payload.remove('battleSimulator');
  }
  final assets = payload['assets'] as Map;
  for (final kind in ['pokemonColors', 'shinyPokemonColors']) {
    final colors = assets.putIfAbsent(kind, () => <String, dynamic>{});
    for (final id in (assets['pokemon'] as Map).keys) {
      colors.putIfAbsent(id, () => 0xff808080);
    }
  }
  for (final row in (payload['species'] as Map).values) {
    (row as Map).putIfAbsent('wildHeldItems', () => <dynamic>[]);
  }
  return payload;
}

/// Prefix of the PNG data URLs that the fixtures use for their images.
const pngDataPrefix = 'data:image/png;base64,';

/// The data.json and sprites.bin bytes of [payload], whose images are PNG
/// data URLs: the images are moved into the sprite pack, as the exporter does.
///
/// [payload] is not changed. A value that is not a data URL is kept, so that
/// the app can refuse it.
({Uint8List json, Uint8List sprites}) catalogFiles(JsonMap payload) {
  final pack = BytesBuilder(copy: false)..add(SpritePack.magic);
  final assets = <String, dynamic>{};
  for (final MapEntry(:key, :value) in jsonObject(payload['assets']).entries) {
    if (!SpritePack.kinds.contains(key)) {
      assets[key] = value;
      continue;
    }
    assets[key] = {
      for (final image in jsonObject(value).entries)
        image.key: switch (image.value) {
          final String url when url.startsWith(pngDataPrefix) => () {
            final png = base64Decode(url.substring(pngDataPrefix.length));
            final range = [pack.length, png.length];
            pack.add(png);
            return range;
          }(),
          final other => other,
        },
    };
  }
  final sprites = pack.takeBytes();
  assets['spritePack'] = {
    'size': sprites.length,
    'sha256': const DartSha256()
        .hashSync(sprites)
        .bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join(),
  };
  return (
    json: utf8.encode(jsonEncode({...payload, 'assets': assets})),
    sprites: sprites,
  );
}

/// Reads [payload], whose images are PNG data URLs, like the app reads the
/// files of [catalogFiles].
DexData catalogOf(JsonMap payload) {
  final files = catalogFiles(payload);
  return CatalogImporter.readFiles(files.json, files.sprites);
}

/// Reads the published catalog at [path], a data.json with its sprites.bin
/// next to it, for the tests that set `RADICALDEX_CATALOG_JSON`.
DexData publishedCatalog(String path) => CatalogImporter.readFiles(
  File(path).readAsBytesSync(),
  File('${File(path).parent.path}/sprites.bin').readAsBytesSync(),
);

/// [payload] as the app reads it: with its images replaced by their ranges in
/// the sprite pack of [catalogFiles].
JsonMap packedPayload(JsonMap payload) =>
    jsonObject(jsonDecode(utf8.decode(catalogFiles(payload).json)));
