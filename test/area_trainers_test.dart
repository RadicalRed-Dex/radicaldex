import 'dart:convert' show jsonDecode, jsonEncode;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/dex_pokemons.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/area_trainers.dart';

import 'support/area_trainer_fixture.dart';
import 'support/bugsy_fixture.dart';
import 'support/catalog_builder.dart';

List<AreaTrainerGroup> previewGroups(
  DexData data, {
  bool hardcore = false,
  bool minimalGrinding = false,
}) => AreaTrainerCatalog(data).groupsForArea(
  data.areas.first,
  mode: GameMode.of(hardcore: hardcore, minimalGrinding: minimalGrinding),
);

void main() {
  test('actual Bugsy 47 changes from four to six Pokemon; both battles retain Rain', () {
    final data = bugsyFixture();
    final before = jsonEncode(data.source.json);
    final area = data.areas.singleWhere((a) => a.id == '3-44');
    final catalog = AreaTrainerCatalog(data);
    AreaTrainerBattle battle(int id, bool hardcore) => catalog
        .groupsForArea(area, mode: GameMode.of(hardcore: hardcore))
        .expand((g) => g.battles)
        .singleWhere((b) => b.trainers.first.id == id);
    expect(battle(47, false).trainers.single.pokemon.map((p) => p.speciesId), [
      1317,
      166,
      123,
      212,
    ]);
    expect(battle(47, true).trainers.single.pokemon.map((p) => p.speciesId), [
      1273,
      212,
      123,
      1317,
      969,
      955,
    ]);
    expect(
      battle(47, false).trainers.single.pokemon,
      hasLength(4),
      reason: 'Returning to Default must not reuse the HC cache.',
    );
    for (final id in [8, 47]) {
      for (final hardcore in [false, true]) {
        final selected = battle(id, hardcore);
        expect(
          areaBattleEffectLabels(data, selected.rules),
          contains('Rain (area weather)'),
        );
        if (hardcore) {
          expect(
            selected.trainers.single.pokemon.every(
              (p) => p.level['kind'] == 'playerPartyMaximum',
            ),
            isTrue,
          );
          expect(
            selected.trainers.single.pokemon.first.levelDescription,
            contains('highest level in your party'),
          );
        }
      }
    }
    final native = data.trainers
        .singleWhere((t) => t.id == 47)
        .hardcoreTeam
        .first;
    expect(
      DexPokemons.resolveTrainerLevel(native.levelDefinition!, levelCap: 100),
      isNull,
    );
    expect(
      DexPokemons.resolveTrainerLevel(
        native.levelDefinition!,
        partyMaximumLevel: 36,
      ),
      36,
    );
    expect(jsonEncode(data.source.json), before);
  });
  test('native battles group opponents and distinguish the allied partner', () {
    final data = areaTrainerFixture();
    final before = jsonEncode(data.source.json);
    final groups = previewGroups(data);
    final battle = groups
        .expand((g) => g.battles)
        .singleWhere((b) => b.format == 'double');
    expect(battle.trainers.map((t) => t.id), [8001, 8002, 8003]);
    expect(battle.trainers.map((t) => t.isPartner), [false, false, true]);
    expect(battle.formatLabel, 'Double Battle');
    expect(battle.trainers.first.sprite, isNotEmpty);
    expect(groups.expand((g) => g.battles), hasLength(2));
    expect(jsonEncode(data.source.json), before);
  });

  test('headers preserve item requirements and After/Before progression', () {
    final payload = areaTrainerPayload();
    payload['battles'][0]['availability'][0]['requirements'].add({
      'kind': 'milestone',
      'milestoneId': 'milestone:Misty',
      'completed': false,
    });
    final groups = previewGroups(catalogOf(payload));
    expect(
      groups.first.conditions,
      contains('If you have ${payload['items']['1']['name']}'),
    );
    expect(groups.last.cap, 1);
    expect(groups.last.conditions, ['After Brock', 'Before Misty']);
  });

  test('fixed, relative, zero offset and unknown levels remain distinct', () {
    final pokemon = previewGroups(areaTrainerFixture())
        .last
        .battles
        .first
        .trainers
        .first
        .pokemon;
    expect(pokemon.map((p) => p.levelLabel), [
      '42',
      '-1',
      '-0',
      '?',
      '250',
      '?',
    ]);
    expect(pokemon[1].levelDescription, contains('level cap'));
    expect(pokemon.last.levelDescription, contains('not fully known'));
  });

  test('Hardcore switches every team variant of the trainer', () {
    final data = areaTrainerFixture();
    expect(
      previewGroups(data).last.battles.first.trainers.first.pokemon,
      hasLength(6),
    );
    final team = previewGroups(
      data,
      hardcore: true,
    ).last.battles.first.trainers.first.pokemon;
    expect(team, hasLength(1));
    expect(team.single.speciesId, 3);
    expect(team.single.levelLabel, '44');
  });

  test('team shiny markers are independent of the caught collection', () {
    final payload = areaTrainerPayload();
    payload['trainers']['8001']['teams'][0]['pokemon'][0]['shiny'] = true;
    final pokemon = previewGroups(catalogOf(payload))
        .last
        .battles
        .first
        .trainers
        .first
        .pokemon;
    expect(pokemon.first.shiny, isTrue);
    expect(pokemon[1].shiny, isFalse);
  });

  test(
    'matching Mega Stones change only the preview, with separate X/Y rules',
    () {
      for (final (species, item, shown) in [
        (3, 533, 869),
        (3, 1, 3),
        (150, 546, 882),
        (150, 547, 883),
        (150, 533, 150),
        (536, 487, 919), // Primal Dialga holding the Adamant Orb
      ]) {
        final payload = areaTrainerPayload();
        payload['trainers']['8001']['teams'][0]['pokemon'] = [
          {
            ...previewPokemon(species, {'kind': 'fixed', 'value': 42}),
            'heldItemId': item,
          },
        ];
        final data = catalogOf(payload);
        final before = jsonEncode(data.source.json);
        final member = previewGroups(data)
            .last
            .battles
            .first
            .trainers
            .first
            .pokemon
            .single;
        expect(member.speciesId, species);
        expect(member.displaySpeciesId, shown);
        expect(jsonEncode(data.source.json), before);
      }
    },
  );

  test(
    'Mega previews respect mode requirements and reject ambiguous target rules',
    () {
      final payload = areaTrainerPayload();
      for (final team in payload['trainers']['8001']['teams'] as List) {
        team['pokemon'] = [
          {
            ...previewPokemon(150, {'kind': 'fixed', 'value': 42}),
            'heldItemId': 546,
          },
        ];
      }
      final rule = (payload['formChanges'] as List).singleWhere(
        (r) => r['itemId'] == 546,
      );
      rule['availability'] = [
        {
          'requirements': [
            {'kind': 'setting', 'setting': 'hardcore', 'enabled': true},
          ],
        },
      ];
      final data = catalogOf(payload);
      expect(
        previewGroups(data)
            .last
            .battles
            .first
            .trainers
            .first
            .pokemon
            .single
            .displaySpeciesId,
        150,
      );
      expect(
        previewGroups(
          data,
          hardcore: true,
        ).last.battles.first.trainers.first.pokemon.single.displaySpeciesId,
        882,
      );
      (payload['formChanges'] as List).add({
        ...jsonObject(rule),
        'formSpeciesIds': [883],
      });
      final ambiguous = previewGroups(catalogOf(payload), hardcore: true);
      expect(
        ambiguous
            .last
            .battles
            .first
            .trainers
            .first
            .pokemon
            .single
            .displaySpeciesId,
        150,
      );
    },
  );

  test('the live puzzle selector excludes the unused normal and Hardcore fallback parties', () {
    for (final (areaId, hardcore) in [
      ('5-2', false),
      ('5-2', true),
      ('7-8', false),
      ('7-8', true),
    ]) {
      final payload = areaTrainerPayload();
      payload['battles'] = [payload['battles'][0]];
      payload['battles'][0]['areaId'] = areaId;
      payload['battles'][0]['availability'][0]['requirements'] = [
        {
          'kind': 'setting',
          'setting': 'trainingTeam',
          'enabled': true,
          'challenge': 'puzzle',
        },
      ];
      final teams = payload['trainers']['8001']['teams'] as List;
      for (final team in teams) {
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
              {
                'kind': 'setting',
                'setting': 'trainingTeam',
                'enabled': true,
                'challenge': 'puzzle',
              },
            ],
          },
        ],
        'pokemon': [
          previewPokemon(2, {'kind': 'fixed', 'value': 100}),
        ],
      });
      final data = catalogOf(payload);
      final group = AreaTrainerCatalog(data)
          .groupsForArea(
            data.areas.singleWhere((a) => a.id == areaId),
            mode: GameMode.of(hardcore: hardcore),
          )
          .single;
      expect(group.conditions, ['Puzzle challenge']);
      expect(group.battles.single.trainers.single.pokemon.single.speciesId, 2);
    }
  });

  test('equal sprites and levels never hide a different complete team', () {
    for (final field in [
      'heldItemId',
      'moveIds',
      'abilitySelection',
      'natureId',
      'ivs',
      'evs',
    ]) {
      final payload = areaTrainerPayload();
      payload['battles'] = [payload['battles'][0]];
      final teams = payload['trainers']['8001']['teams'] as List;
      final changed = jsonObject(jsonDecode(jsonEncode(teams.first)));
      final member = changed['pokemon'][0];
      switch (field) {
        case 'heldItemId':
          member[field] = 1;
          break;
        case 'moveIds':
          member[field] = [33];
          break;
        case 'abilitySelection':
          member[field] = 'hidden';
          break;
        case 'natureId':
          member[field] = 1;
          break;
        case 'ivs':
          member[field]['hp'] = 30;
          break;
        case 'evs':
          member[field]['hp'] = 4;
          break;
      }
      teams.add(changed);
      expect(
        previewGroups(catalogOf(payload)).single.battles,
        hasLength(2),
        reason: field,
      );
    }
  });

  test('MGM is separate from Hardcore and Hardcore implies MGM', () {
    final payload = areaTrainerPayload();
    final normal = payload['trainers']['8001']['teams'][0];
    final mgm = jsonObject(normal)
      ..['pokemon'] = [
        previewPokemon(2, {'kind': 'fixed', 'value': 30}),
      ];
    mgm['availability'] = [
      {
        'requirements': [
          {'kind': 'setting', 'setting': 'hardcore', 'enabled': false},
          {'kind': 'setting', 'setting': 'minimalGrinding', 'enabled': true},
        ],
      },
    ];
    normal['availability'][0]['requirements'].add({
      'kind': 'setting',
      'setting': 'minimalGrinding',
      'enabled': false,
    });
    payload['trainers']['8001']['teams'].add(mgm);
    final data = catalogOf(payload);
    final normalTeam = previewGroups(data)
        .last
        .battles
        .first
        .trainers
        .first
        .pokemon;
    final mgmTeam = previewGroups(
      data,
      minimalGrinding: true,
    ).last.battles.first.trainers.first.pokemon;
    final hardcoreTeam = previewGroups(
      data,
      hardcore: true,
    ).last.battles.first.trainers.first.pokemon;
    expect(normalTeam.first.speciesId, 1);
    expect(mgmTeam.single.speciesId, 2);
    expect(hardcoreTeam.single.speciesId, 3);
  });

  test(
    'duplicate paths collapse but separate conditions and rematches remain',
    () {
      final payload = areaTrainerPayload();
      final battle = jsonObject(payload['battles'][0]);
      (payload['battles'] as List).add({...battle, 'id': 'duplicate:path'});
      (payload['battles'] as List).add({
        ...battle,
        'id': 'rematch:path',
        'availability': [
          {
            'requirements': <dynamic>[],
            'stage': 'rematch',
            'rematchIndex': 1,
            'opponentTrainerIds': [8001],
            'format': 'single',
            'requirementsIncomplete': true,
          },
        ],
      });
      final groups = previewGroups(catalogOf(payload));
      expect(groups.expand((g) => g.battles), hasLength(3));
      final rematch = groups.singleWhere(
        (g) => g.conditions.contains('Rematch 1'),
      );
      expect(rematch.conditionsIncomplete, isTrue);
    },
  );

  test(
    'no starter or sequential relationship is inferred from trainer names',
    () {
      final payload = areaTrainerPayload();
      payload['trainers']['8002']['displayName'] = 'Ace Trainer Alice';
      payload['battles'] = [
        for (final id in [8001, 8002])
          {
            'id': 'separate:$id',
            'areaId': '4-1',
            'trainerId': id,
            'availability': [
              {
                'requirements': <dynamic>[],
                'opponentTrainerIds': [id],
                'format': 'single',
              },
            ],
          },
      ];
      final groups = previewGroups(catalogOf(payload));
      expect(groups.single.conditions, isEmpty);
      expect(groups.single.battles, hasLength(2));
      expect(
        groups.single.battles.every(
          (b) => b.trainers.length == 1 && b.formatLabel == null,
        ),
        isTrue,
      );
    },
  );

  test('an explicit back-to-back format supports the combined card', () {
    final payload = areaTrainerPayload();
    payload['battles'][1]['availability'][0]['format'] = 'backToBack';
    final battle = previewGroups(catalogOf(payload)).first.battles.single;
    expect(battle.formatLabel, 'Back to Back');
  });

  test('preserved business links form a single ordered card without repeating the continuation', () {
    final payload = areaTrainerPayload();
    payload['battles'][0]['nextBattleId'] = 'preview:double';
    payload['battles'][1]['availability'][0]['requirements'] =
        payload['battles'][0]['availability'][0]['requirements'];
    final groups = previewGroups(catalogOf(payload));
    final battle = groups.single.battles.single;
    expect(battle.sequence.map((b) => b.recordId), [
      'preview:single',
      'preview:double',
    ]);
    expect(battle.following.single.trainers.last.isPartner, isTrue);
  });

  test('starter type is shown from its own requirement, not inferred from the opponent', () {
    final payload = areaTrainerPayload();
    payload['battles'][0]['availability'][0]['requirements'] = [
      {
        'kind': 'starterType',
        'typeIds': [11],
      },
    ];
    final groups = previewGroups(catalogOf(payload));
    expect(
      groups.expand((g) => g.conditions),
      contains('If you chose a Water-type starter'),
    );
  });

  test('invalid or cyclic business battle links are rejected on import', () {
    for (final target in ['missing:battle', 'preview:single']) {
      final payload = areaTrainerPayload();
      payload['battles'][0]['nextBattleId'] = target;
      expect(() => catalogOf(payload), throwsFormatException);
    }
  });

  test(
    'different battle rules are retained and have player-facing descriptions',
    () {
      final payload = areaTrainerPayload();
      final variant = payload['battles'][0]['availability'][0];
      variant['rules'] = [
        {
          'kind': 'playerPartyStatus',
          'partySlot': 0,
          'status': 'frostbite',
          'checkImmunities': true,
        },
      ];
      final data = catalogOf(payload);
      final battle = previewGroups(data).last.battles.first;
      expect(battle.rules.single['kind'], 'playerPartyStatus');
      expect(
        areaBattleEffectLabels(data, battle.rules).single,
        'Your Pokémon 1 starts frostbitten (unless immune)',
      );
    },
  );

  test('accepted weather, terrain and field-rule labels reach the preview unchanged', () {
    final payload = areaTrainerPayload();
    payload['battles'][0]['availability'][0]['rules'] = [
      {
        'kind': 'weather',
        'weather': 'rain',
        'permanent': true,
        'label': 'Permanent Rain',
      },
      {
        'kind': 'battleEffect',
        'effectId': 'sereneGrace',
        'label': 'Serene Grace effect on the opponent',
      },
    ];
    final data = catalogOf(payload);
    expect(
      areaBattleEffectLabels(
        data,
        previewGroups(data).last.battles.first.rules,
      ),
      ['Permanent Rain', 'Serene Grace effect on the opponent'],
    );
  });

  test(
    'known initial team statuses stay attached to their Pokemon and mode',
    () {
      final payload = areaTrainerPayload();
      payload['trainers']['8001']['teams'][1]['pokemon'][0]['initialStatus'] =
          'burn';
      final data = catalogOf(payload);
      final normal = previewGroups(data).last.battles.first.trainers.first;
      final hardcore = previewGroups(
        data,
        hardcore: true,
      ).last.battles.first.trainers.first;
      expect(areaTrainerStatusLabels(data, normal), isEmpty);
      expect(
        areaTrainerStatusLabels(data, hardcore).single,
        contains('starts burned'),
      );
    },
  );

  test('the three starter groups stay consecutive before Oak and its linked continuation', () {
    final data = catalogOf(areaTrainerStoryPayload());
    final groups = previewGroups(data);
    expect(groups, hasLength(4));
    for (final group in groups.take(3)) {
      expect(group.conditions.single, startsWith('If you chose a '));
      expect(group.battles.single.trainers.single.name, 'Rival Terry');
    }
    final oak = groups.last.battles.single;
    expect(groups.last.conditions.single, contains('If you have'));
    expect(oak.sequence.map((b) => b.recordId), ['lab:oak1', 'lab:oak2']);
  });

  test('Route 22 first and second encounters form two blocks of three starter variants', () {
    final data = catalogOf(areaTrainerStoryPayload());
    final area = data.areas.singleWhere((a) => a.id == '3-41');
    final groups = AreaTrainerCatalog(data)
        .groupsForArea(area, mode: GameMode.normal);
    expect(groups.map((g) => g.cap), [0, 0, 0, 15, 15, 15]);
    for (final group in groups.take(3)) {
      expect(group.conditions, contains('First encounter'));
      expect(group.battles, hasLength(1));
    }
    for (final group in groups.skip(3)) {
      expect(
        group.conditions,
        containsAll(['After Clair', 'Second encounter']),
      );
      expect(group.battles, hasLength(1));
    }
  });

  final fullPath = Platform.environment['RADICALDEX_CATALOG_JSON'];
  test(
    'the full catalog builds all area previews in both modes',
    () {
      // The optional reference is independent of the committed fixture.
      final data = publishedCatalog(fullPath!);
      final catalog = AreaTrainerCatalog(data);
      final lab = data.areas.singleWhere((area) => area.id == '4-3');
      final labGroups = catalog.groupsForArea(lab, mode: GameMode.normal);
      final oak = labGroups
          .expand((g) => g.battles)
          .singleWhere((b) => b.trainers.first.id == 200);
      expect(oak.sequence.map((b) => b.trainers.first.id), [200, 210]);
      final route22 = data.areas.singleWhere((area) => area.id == '3-41');
      final rivalGroups = catalog.groupsForArea(route22, mode: GameMode.normal);
      expect(
        rivalGroups.map((g) => g.cap),
        [0, 0, 0, 15, 15, 15],
        reason: 'Use the JSON generated by the current exporter, including story phases.',
      );
      final school = data.areas.singleWhere((area) => area.id == '5-2');
      final maniac = data.areas.singleWhere((area) => area.id == '7-8');
      final cerulean = data.areas.singleWhere((area) => area.id == '3-3');
      final route3 = data.areas.singleWhere((area) => area.id == '3-21');
      final route21 = data.areas.singleWhere((area) => area.id == '3-39');
      final forest = data.areas.singleWhere((area) => area.id == '1-0');
      for (final hardcore in [false, true]) {
        final puzzle = catalog.groupsForArea(
          school,
          mode: GameMode.of(hardcore: hardcore),
        );
        expect(puzzle.single.conditions, ['Puzzle challenge']);
        expect(
          puzzle.single.battles.single.trainers.single.pokemon,
          hasLength(6),
        );
        expect(
          puzzle.single.battles.single.trainers.single.pokemon.every(
            (p) => p.speciesId == 303,
          ),
          isTrue,
        );
        final secondPuzzle = catalog.groupsForArea(
          maniac,
          mode: GameMode.of(hardcore: hardcore),
        );
        expect(secondPuzzle.single.conditions, ['Puzzle challenge']);
        expect(secondPuzzle.single.conditionsIncomplete, isFalse);
        expect(
          secondPuzzle.single.battles.single.trainers.single.pokemon.map(
            (p) => p.speciesId,
          ),
          [382, 1091, 92, 504, 585, 689],
        );
        final grunt = catalog
            .groupsForArea(cerulean, mode: GameMode.of(hardcore: hardcore))
            .expand((g) => g.battles)
            .where((b) => b.trainers.first.id == 355);
        expect(grunt, hasLength(1));
        final trees = catalog.groupsForArea(
          forest,
          mode: GameMode.of(hardcore: hardcore),
        );
        expect(trees.single.conditionsIncomplete, isFalse);
        for (final (area, identical, changed) in [
          (route3, 90, 101),
          (route21, 229, 686),
        ]) {
          final battles = catalog
              .groupsForArea(area, mode: GameMode.of(hardcore: hardcore))
              .expand((g) => g.battles)
              .toList();
          expect(
            battles.where((b) => b.trainers.single.id == identical),
            hasLength(1),
          );
          expect(battles.any((b) => b.trainers.first.id == changed), isTrue);
        }
        for (final area in data.areas) {
          final groups = catalog.groupsForArea(
            area,
            mode: GameMode.of(hardcore: hardcore),
          );
          for (final battle in groups.expand((g) => g.battles)) {
            expect(battle.trainers, isNotEmpty);
            for (final trainer in battle.trainers) {
              expect(trainer.pokemon.length, lessThanOrEqualTo(6));
              for (final member in trainer.pokemon) {
                expect(data.species.containsKey(member.speciesId), isTrue);
                expect(
                  data.species.containsKey(member.displaySpeciesId),
                  isTrue,
                );
              }
            }
          }
        }
      }
    },
    skip: fullPath == null
        ? 'Set RADICALDEX_CATALOG_JSON to the complete data.json.'
        : false,
  );
}
