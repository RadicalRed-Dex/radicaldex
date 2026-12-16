import 'dart:convert' show jsonDecode;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_pokemons.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/evolution_catalog.dart';
import 'package:radicaldex/services/move_catalog.dart';

import 'support/fixture.dart';
import 'support/area_trainer_fixture.dart';

import 'package:radicaldex/models/stat.dart';

import 'support/catalog_builder.dart';

JsonMap _partialTrainerStatsPayload() {
  final payload = sourcePayload();
  final trainer = (payload['trainers'] as Map).values.first;
  for (final team in trainer['teams'] as List) {
    final pokemon = team['pokemon'][0] as Map;
    for (final field in [
      'ivs',
      'evs',
      'natureId',
      'abilityId',
      'abilitySelection',
    ]) {
      pokemon.remove(field);
    }
    pokemon['statsIncomplete'] = true;
  }
  return payload;
}

void main() {
  late DexData data;
  setUp(() => data = sourceFixture());

  test('a catalog keeps its source and fills the display models', () {
    expect(data.source.json['schemaVersion'], CatalogSource.schemaVersion);
    expect(data.source.json, packedPayload(sourcePayload()));
    expect(data.species[1]!.stats.hp, 45);
    expect(data.species[1]!.abilities[0].abilityId, 34);
    expect(data.species[1]!.abilities[1].abilityId, 65);
    expect(data.natureStatLabels(13), ['Speed', 'Sp. Atk']);
    expect(data.caps.first.normalCap, 15);
    expect(data.caps.last.normalCap, 100);
    expect(data.areas.first.id, '4-1');
    expect(data.areas.first.name, "Pallet Town Player's House 2F");
    expect(data.source.areaGroups, hasLength(20));
  });

  test(
    'area and source catalogs are filled from data.json, not left empty',
    () {
      final catalog = AreaCatalog.fromData(data);
      final moon = catalog.entries.singleWhere(
        (entry) => entry.area.id == '1-1',
      );
      expect(moon.pokemonCount, greaterThan(0));
      expect(moon.sections, contains(AreaSection.pokemon));
      expect(
        data.source.acquisitionsAt('1-95').map((row) => row.itemId),
        contains(709),
      );
      expect(
        data
            .whereToFindItems(709)[DexAreasType.itemStandard]!
            .map((row) => row.areaName),
        contains('Power Plant'),
      );
      final centers = data.areas.where(
        (area) => area
            .fixedOf(DexAreasType.fixedGift)
            .any((group) => group.pokemonIds.contains(410)),
      );
      expect(centers, isEmpty);
      final codeReward = data.source.acquisitions.singleWhere(
        (row) =>
            row.kind == AcquisitionKind.pokemon &&
            row.speciesId == 410 &&
            row.method == 'mysteryGift',
      );
      expect(codeReward.areaIds, hasLength(15));
    },
  );

  test(
    'encounter rates use data.json percentages and keep missing values unknown',
    () {
      final unknown = DexAreaWildPokemons(species: 1, minLevel: 3, maxLevel: 5);
      final known = DexAreaWildPokemons(
        species: 1,
        minLevel: 3,
        maxLevel: 5,
        probabilityPercent: 8,
      );
      expect(unknown.probabilityPercent, isNull);
      expect(known.probabilityPercent, 8);
      expect(
        DexAreaSpecies(
          areaName: 'Unknown',
          pokemons: [unknown],
        ).probabilityLabel,
        isNull,
      );
      expect(
        DexAreaSpecies(areaName: 'Known', pokemons: [known]).probabilityLabel,
        '8%',
      );
    },
  );

  test('evolution text and tutor catalog read the imported data', () {
    final evolution = data.species[1]!.evolutions.first;
    expect(evolution.pokemonId, 2);
    expect(EvolutionCatalog(data).methodText(evolution), 'Lv. 16');
    final catalog = MoveCatalog.fromData(data);
    expect(
      catalog
          .movesFor(data.species[1]!, MoveLearnMethod.tutor)
          .map((row) => row.move.id)
          .toSet(),
      data.species[1]!.tutorMoves.where((id) => id != 0).toSet(),
    );
    expect(
      catalog.movesFor(data.species[1]!, MoveLearnMethod.tm).first.prefix,
      startsWith('TM'),
    );
  });

  test(
    'trainer variants, selectors and native level definitions survive import',
    () {
      final trainer = data.trainers.first;
      expect(
        trainer.teamVariants,
        data.source.json['trainers']['${trainer.id}']['teams'],
      );
      final pokemon = data.trainers
          .expand((trainer) => [...trainer.normalTeam, ...trainer.hardcoreTeam])
          .firstWhere(
            (pokemon) =>
                pokemon.levelDefinition?['kind'] == 'levelCap' &&
                pokemon.levelDefinition?['calculationIncomplete'] != true,
          );
      expect(pokemon.level, 0);
      expect(
        DexPokemons.resolveTrainerLevel(pokemon.levelDefinition!, levelCap: 50),
        (50 + (pokemon.levelDefinition!['adjustment'] as int)).clamp(1, 100),
      );
      expect(DexPokemons.resolveTrainerLevel(pokemon.levelDefinition!), isNull);
      expect(() => pokemon.levelForStats, throwsStateError);
      expect(pokemon.abilitySelection, isNot(TrainerAbilitySelection.unknown));
    },
  );

  test(
    'explicitly unknown trainer stats import in both modes without fake zeros',
    () {
      final payload = _partialTrainerStatsPayload();
      final parsed = catalogOf(payload);
      final trainer = parsed.trainers.first;
      for (final pokemon in [
        trainer.normalTeam.first,
        trainer.hardcoreTeam.first,
      ]) {
        expect(pokemon.ivs, isEmpty);
        expect(pokemon.evs, isEmpty);
        expect(pokemon.ivs, isEmpty);
        expect(pokemon.evs, isEmpty);
        expect(pokemon.nature, -1);
        expect(pokemon.abilitySelection, TrainerAbilitySelection.unknown);
        expect(pokemon.moves, isNotEmpty);
        expect(pokemon.levelDefinition, isNotNull);
      }
      expect(parsed.source.json, packedPayload(payload));
      expect(
        trainer.teamVariants.first['pokemon'][0]['statsIncomplete'],
        isTrue,
      );
      expect(
        trainer.teamVariants.first['pokemon'][0].containsKey('ivs'),
        isFalse,
      );
    },
  );

  test(
    'known stats remain strict and a missing unmarked field is rejected',
    () {
      final payload = _partialTrainerStatsPayload();
      final trainer = (payload['trainers'] as Map).values.first;
      trainer['teams'][0]['pokemon'][0].remove('statsIncomplete');
      expect(() => catalogOf(payload), throwsFormatException);
      expect(() => sourceStats(null), throwsFormatException);
      expect(
        () => sourceStats(<String, dynamic>{}, allowMissing: true),
        throwsFormatException,
      );
      expect(
        () => sourceStats(<dynamic>[], allowMissing: true),
        throwsFormatException,
      );
      final named = {for (final stat in statNames) stat: 31};
      expect(sourceStats(named, allowMissing: true), List.filled(6, 31));
      expect(sourceStats(null, allowMissing: true), isEmpty);
    },
  );

  test(
    'compatibility teams honor the script custom-party selector in both modes',
    () {
      final payload = areaTrainerPayload();
      payload['battles'] = [payload['battles'][0]];
      payload['battles'][0]['availability'][0]['requirements'] = [
        {'kind': 'setting', 'setting': 'trainingTeam', 'enabled': true},
      ];
      final teams = payload['trainers']['8001']['teams'] as List;
      for (final team in teams) {
        team['pokemon'] = [
          previewPokemon(1, {'kind': 'fixed', 'value': 5}),
        ];
        team['availability'][0]['requirements'].add({
          'kind': 'setting',
          'setting': 'trainingTeam',
          'enabled': false,
        });
      }
      teams.add({
        'availability': [
          {
            'requirements': [
              {'kind': 'setting', 'setting': 'trainingTeam', 'enabled': true},
            ],
          },
        ],
        'pokemon': [
          previewPokemon(3, {'kind': 'fixed', 'value': 100}),
        ],
      });
      final parsed = catalogOf(payload);
      final trainer = parsed.trainers.singleWhere((t) => t.id == 8001);
      expect(trainer.normalTeam.single.species, 3);
      expect(trainer.hardcoreTeam.single.species, 3);
      expect(
        parsed.source.json,
        packedPayload(payload),
        reason:
            'Preserve fallback data without exposing it as the active party.',
      );
    },
  );
  test('future schemas and dangling acquisition references are rejected', () {
    final future = sourcePayload()
      ..['schemaVersion'] = CatalogSource.schemaVersion + 1;
    expect(() => catalogOf(future), throwsFormatException);
    final invalid = sourcePayload();
    invalid['acquisitions'][0]['itemId'] = 999999;
    expect(() => catalogOf(invalid), throwsFormatException);
  });

  test('sections the screens rely on are required', () {
    for (final change in <void Function(JsonMap)>[
      (p) => p.remove('catalogVersion'),
      (p) => p['catalogVersion'] = -1,
      (p) => p.remove('restrictions'),
      (p) => p['restrictions'].remove('moveLearning'),
      (p) => p.remove('trainerDex'),
      (p) => p.remove('areaChapters'),
      (p) => p['assets'].remove('pokemonColors'),
      (p) => p['assets']['pokemonColors'].remove('1'),
      (p) => p['species']['1'].remove('wildHeldItems'),
      (p) => p['battleSimulator']['areaId'] = 'missing',
      (p) => p['carePackages'] = {'activation': <String, dynamic>{}},
    ]) {
      final payload = sourcePayload();
      change(payload);
      expect(() => catalogOf(payload), throwsFormatException);
    }
  });

  test('sprite colors come from the catalog', () {
    final payload = sourcePayload();
    payload['assets']['pokemonColors']['1'] = 0xff123456;
    expect(catalogOf(payload).sprites['1']!.color, 0xff123456);
  });

  final realPath = Platform.environment['RADICALDEX_CATALOG_JSON'];
  test(
    'the full catalog can be imported and round-tripped',
    () {
      final raw = jsonObject(jsonDecode(File(realPath!).readAsStringSync()));
      final full = publishedCatalog(realPath);
      expect(full.species, hasLength(1350));
      expect(full.areas, hasLength(232));
      expect(full.trainers, hasLength(569));
      final partial = full.trainers.where(
        (t) => [
          ...t.normalTeam,
          ...t.hardcoreTeam,
        ].any((p) => p.ivs.length != 6 || p.evs.length != 6),
      );
      expect(partial.map((t) => t.id).toSet(), {
        674,
        692,
        694,
        695,
        696,
        697,
        698,
        700,
      });
      for (final trainer in full.trainers) {
        expect(
          [
            ...trainer.normalTeam,
            ...trainer.hardcoreTeam,
          ].any((p) => p.species == 23 && p.level == 5),
          isFalse,
          reason:
              'Unused level-5 Ekans must not replace a custom party (${trainer.id}).',
        );
      }
      final maniac = full.trainers.singleWhere((t) => t.id == 6);
      expect(maniac.normalTeam.map((p) => p.species), [
        382,
        1091,
        92,
        504,
        585,
        689,
      ]);
      expect(maniac.hardcoreTeam.map((p) => p.species), [
        382,
        1091,
        92,
        504,
        585,
        689,
      ]);
      expect(
        full.source.acquisitions,
        hasLength(raw.containsKey('carePackages') ? 2589 : 2612),
      );
      expect(full.source.raids, hasLength(130));
      expect(full.source.json['trainerDex']['entries'], hasLength(567));
      expect(
        full.whereToFindSpecies(1375)[DexAreasType.fixedTrade]!.single.areaName,
        'Pewter City',
      );
      expect(full.source.json, raw);
    },
    skip: realPath == null
        ? 'Set RADICALDEX_CATALOG_JSON to the complete data.json.'
        : false,
  );
}
