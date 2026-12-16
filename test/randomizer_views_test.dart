import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/trainer_detail.dart';
import 'package:radicaldex/services/ability_catalog.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/imported_save.dart';
import 'package:radicaldex/services/move_catalog.dart';
import 'package:radicaldex/services/save_file.dart';
import 'package:radicaldex/services/settings.dart';

import 'support/area_fixture.dart';
import 'support/catalog_builder.dart';
import 'support/save_builder.dart';

// With Trainer ID 45930 and Secret ID 36901 (normal tables), the game turns
// species 1 into 1006 and species 2 into 610, move 1 into 584 for species 1
// and 716 for species 2, and ability 4 into 37 for species 1.
DexData _catalog() {
  final payload = areaPayload();
  payload['randomizer'] = jsonDecode(
    File('test/fixtures/randomizer.json').readAsStringSync(),
  );
  addSpecies(payload, speciesRow(1006, 'Random Alpha'));
  addSpecies(payload, speciesRow(610, 'Random Beta'));
  (payload['moves'] as Map)['584'] = moveRow(584, 'Random Move A');
  (payload['moves'] as Map)['716'] = moveRow(716, 'Random Move B');
  (payload['abilities'] as Map)['37'] = {
    'id': 37,
    'names': ['Random Ability'],
    'description': '',
  };
  return catalogOf(payload);
}

Future<void> _import(List<int> flags) async {
  final builder = SaveBuilder()
    ..player('SRI', trainerId: 45930, secretId: 36901);
  flags.forEach(builder.setFlag);
  await ImportedSave.import(builder.build(), 'test.sav');
}

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_random_');
    Hive.init(directory.path);
    await Hive.openBox<String>(Settings.boxName);
  });
  setUp(() => Hive.box<String>(Settings.boxName).clear());
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  List<String> levelMoves(DexData data, int speciesId) => [
    for (final entry in MoveCatalog.fromData(
      data,
    ).movesFor(data.species[speciesId]!, MoveLearnMethod.level))
      entry.move.name,
  ];

  List<int> wildSpecies(DexData data) => [
    for (final group in AreaCatalog.fromData(
      data,
    ).entryForIndex(0)!.pokemon.where((g) => g.label.startsWith('Walking')))
      for (final encounter in group.encounters) encounter.species.id,
  ];

  test('without a save, the catalog is unchanged', () {
    final data = _catalog();
    expect(levelMoves(data, 1).toSet(), {'Alpha Move'});
    expect(wildSpecies(data).toSet(), {1, 2});
  });

  test(
    'the save randomizers change moves, abilities and wild Pokémon',
    () async {
      await _import([
        SaveFlags.speciesRandomizer,
        SaveFlags.learnsetRandomizer,
        SaveFlags.abilityRandomizer,
      ]);
      final data = _catalog();
      expect(levelMoves(data, 1).toSet(), {'Random Move A'});
      expect(levelMoves(data, 2).toSet(), {'Random Move B'});
      expect(
        MoveCatalog.fromData(data)
            .learnersFor(584)
            .level
            .expand((g) => g.pokemon)
            .map((s) => s.id),
        contains(1),
      );
      final abilities = AbilityCatalog.fromData(data)
          .referencesFor(data.species[1]!);
      expect(abilities[1].abilityId, 37);
      expect(wildSpecies(data).toSet(), {1006, 610});

      // Turning the switch off restores the catalog.
      await ImportedSave.setApplyRandomizers(false);
      expect(levelMoves(data, 1).toSet(), {'Alpha Move'});
      expect(wildSpecies(data).toSet(), {1, 2});
      expect(
        AbilityCatalog.fromData(data)
            .referencesFor(data.species[1]!)[1]
            .abilityId,
        4,
      );
    },
  );

  test('only the randomizers the save turns on apply', () async {
    await _import([SaveFlags.learnsetRandomizer]);
    final data = _catalog();
    expect(levelMoves(data, 1).toSet(), {'Random Move A'});
    expect(wildSpecies(data).toSet(), {1, 2});
    expect(
      AbilityCatalog.fromData(data)
          .referencesFor(data.species[1]!)[1]
          .abilityId,
      4,
    );
  });

  test('trainers who are not bosses get the random species', () async {
    await _import([SaveFlags.speciesRandomizer, SaveFlags.abilityRandomizer]);
    final payload = areaPayload();
    payload['randomizer'] = jsonDecode(
      File('test/fixtures/randomizer.json').readAsStringSync(),
    );
    addSpecies(
      payload,
      speciesRow(
        1006,
        'Random Alpha',
        abilities: [
          [0, 0],
          [4, 0],
        ],
      ),
    );
    final abilities = payload['abilities'] as Map;
    for (final id in jsonInts(payload['randomizer']['abilities']['normal'])) {
      abilities['$id'] = {
        'id': id,
        'names': ['Ability $id'],
        'description': '',
      };
    }
    final trainers = payload['trainers'] as Map;
    // Class 84 (Leader) is a boss class: the game keeps its team.
    trainers['2']['classId'] = 84;
    trainers['1']['teams'][0]['pokemon'][0]['abilitySelection'] = 'normalFirst';
    final data = catalogOf(payload);
    final randomizer = SaveRandomizer.current(data)!;
    final catalog = AreaTrainerCatalog(data, randomizer: randomizer);
    AreaTrainerPokemon member(int trainerId) => catalog
        .teamsForMode(trainerId, mode: GameMode.normal)
        .single
        .pokemon
        .single;

    final random = member(1);
    expect((random.originalSpeciesId, random.speciesId), (1, 1006));
    expect(random.randomizer, same(randomizer));
    final details = TrainerPokemonDetails(data, random, postGame: false);
    expect(details.name, 'Random Alpha');
    expect(details.abilities.single.ability.id, randomizer.abilityId(4, 1006));

    // Scripts turn the randomizer off for Lass Anne and Gentleman Komodo.
    expect(randomizer.isBossTrainer(4, 49), isTrue);
    expect(randomizer.isBossTrainer(5, 22), isTrue);
    expect(randomizer.isBossTrainer(6, 49), isFalse);

    final boss = member(2);
    expect((boss.originalSpeciesId, boss.speciesId), (1, 1));
    expect(boss.randomizer, isNull);

    // Without the save randomizer the catalog is unchanged.
    expect(
      AreaTrainerCatalog(data)
          .teamsForMode(1, mode: GameMode.normal)
          .single
          .pokemon
          .single
          .speciesId,
      1,
    );
  });

  test('gifts, statics and starters get the random species', () async {
    await _import([SaveFlags.speciesRandomizer]);
    final payload = areaPayload();
    payload['randomizer'] = jsonDecode(
      File('test/fixtures/randomizer.json').readAsStringSync(),
    );
    addSpecies(payload, speciesRow(1006, 'Random Alpha'));
    addArea(payload, '4-3', "Pallet Town Oak's Lab");
    void pokemon(
      String areaId,
      String method, {
      String? selection,
      int? level,
    }) => addRecord(payload, 'acquisitions', {
      'kind': 'pokemon',
      'method': method,
      'areaIds': [areaId],
      'speciesId': 1,
      'level': ?level,
      'speciesSelection': ?selection,
      'availability': availableFrom(payload, 0),
    });
    pokemon('route-test', 'static', level: 30);
    pokemon('4-3', 'gift', selection: 'choice', level: 5);
    final data = catalogOf(payload);
    List<int> species(String areaId, String label) => [
      for (final group
          in AreaCatalog.fromData(data)
              .entryForIndex(data.areas.indexWhere((a) => a.id == areaId))!
              .pokemon
              .where((g) => g.label == label))
        for (final encounter in group.encounters) encounter.species.id,
    ];
    expect(species('route-test', 'Interact'), [1006]);
    // Checked in game: raid bosses are randomized too.
    final raid = species('route-test', 'Raid Dens (1-star)');
    expect(raid, contains(1006));
    expect(raid, isNot(contains(1)));
    // Checked in game: the starters are randomized too.
    expect(species('4-3', 'Gift'), [1006]);
  });

  test('the locations of a species follow the randomizer', () async {
    await _import([SaveFlags.speciesRandomizer]);
    final data = _catalog();
    final randomizer = SaveRandomizer.current(data);
    List<String?> wild(int id, SaveRandomizer? random) => [
      for (final location in data.whereToFindSpecies(
        id,
        randomizer: random,
      )[DexAreasType.wildDay]!)
        location.areaId,
    ];
    expect(wild(1, null), contains('route-test'));
    expect(wild(1006, null), isEmpty);
    // Species 1 of the walking table is met as 1006 in this game.
    expect(wild(1006, randomizer), contains('route-test'));
    expect(wild(1, randomizer), isNot(contains('route-test')));
  });
}
