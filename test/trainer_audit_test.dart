import 'dart:convert' show base64Decode, jsonEncode;

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/dex_pokemons.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/area_trainers.dart';

import 'support/catalog_builder.dart';
import 'support/trainer_audit_fixture.dart';

void main() {
  late DexData data;
  late AreaTrainerCatalog catalog;
  setUp(() {
    data = trainerAuditFixture();
    catalog = AreaTrainerCatalog(data);
  });
  List<AreaTrainerGroup> groups(
    String id, {
    bool hc = false,
    bool mgm = false,
  }) => catalog.groupsForArea(
    data.areas.singleWhere((a) => a.id == id),
    mode: GameMode.of(hardcore: hc, minimalGrinding: mgm),
  );
  List<AreaTrainerBattle> battles(
    String id, {
    bool hc = false,
    bool mgm = false,
  }) => groups(
    id,
    hc: hc,
    mgm: mgm,
  ).expand((g) => g.battles).expand((b) => b.sequence).toList();

  test(
    'all six EV choices and EXP appear in Default; only EXP in MGM and HC',
    () {
      final normal = battles('8-4');
      expect(normal, hasLength(7));
      expect(
        normal
            .where((b) => b.activity?['kind'] == 'evTraining')
            .map((b) => b.activity!['stat'])
            .toSet(),
        {'hp', 'attack', 'defense', 'speed', 'specialAttack', 'specialDefense'},
      );
      expect(normal.where((b) => b.trainers.single.id == 27), hasLength(2));
      for (final (hc, mgm) in [(true, false), (false, true)]) {
        final restricted = battles('8-4', hc: hc, mgm: mgm);
        expect(restricted, hasLength(1));
        expect(restricted.single.activity?['kind'], 'experienceTraining');
        expect(restricted.single.activity?['price'], 10000);
      }
      expect(
        groups('8-4').expand((g) => g.conditions),
        contains('HP EV Training · \$2,000'),
      );
      expect(
        battles('8-4'),
        hasLength(7),
        reason: 'A mode switch must not poison the Default cache.',
      );
    },
  );

  test(
    'all Metronome wagers share one card and the puzzle has no fake gate',
    () {
      final wager = battles('10-14').single;
      expect(wager.trainers.single.id, 14);
      expect(wager.activity?['stakes'], [10000, 50000, 100000]);
      expect(groups('10-14').single.conditions, ['Metronome gambling']);
      expect(groups('17-0').single.conditions, ['Puzzle challenge']);
      expect(groups('17-0').single.conditionsIncomplete, isFalse);
    },
  );

  test('known native levels have labels, including Double headers and 250', () {
    for (final hc in [false, true]) {
      final previews = [
        for (final area in data.areas)
          ...catalog
              .groupsForArea(area, mode: GameMode.of(hardcore: hc))
              .expand((g) => g.battles)
              .expand((b) => b.sequence)
              .expand((b) => b.trainers)
              .expand((t) => t.pokemon),
      ];
      expect(previews.where((p) => p.levelLabel == '?'), isEmpty);
    }
    final creator = data.trainers.singleWhere((t) => t.id == 24).normalTeam;
    expect(
      creator.every(
        (p) => DexPokemons.resolveTrainerLevel(p.levelDefinition!) == 250,
      ),
      isTrue,
    );
    final misty = data.trainers.singleWhere((t) => t.id == 32);
    expect(
      DexPokemons.resolveTrainerLevel(
        misty.hardcoreTeam.first.levelDefinition!,
        partyMaximumLevel: 70,
      ),
      70,
    );
    expect(
      DexPokemons.resolveTrainerLevel(
        misty.normalTeam.first.levelDefinition!,
        partyMaximumLevel: 70,
      ),
      isNull,
    );
    expect(
      DexPokemons.resolveTrainerLevel(
        misty.normalTeam.first.levelDefinition!,
        partyMaximumLevel: 70,
        hallOfFame: false,
      ),
      68,
    );
    expect(
      DexPokemons.resolveTrainerLevel(
        misty.normalTeam.first.levelDefinition!,
        partyMaximumLevel: 70,
        hallOfFame: true,
      ),
      70,
    );
  });

  test('Pryce lists one relevant transformation and a single grouped frostbite description', () {
    for (final hc in [false, true]) {
      final battle = battles('1-124', hc: hc).single;
      expect(battle.isSingleTrainerDouble, isTrue);
      final effects = areaBattleEffectLabels(
        data,
        battle.rules,
        trainers: battle.trainers,
      );
      expect(effects.where((s) => s.contains('frostbitten')), hasLength(1));
      expect(
        effects.singleWhere((s) => s.contains('frostbitten')),
        contains('1, 2, 3'),
      );
      expect(
        effects.any((s) => s.contains('Mewtwo') || s.contains('Deoxys')),
        isFalse,
      );
      expect(effects.any((s) => s.contains('Kyurem')), isTrue);
      expect(effects.contains('Permanent Trick Room'), hc);
    }
  });

  test('Samantha is Single, while Clair is Double only in her HC rematch', () {
    for (final hc in [false, true]) {
      expect(battles('1-126', hc: hc).single.format, 'single');
      final clair = battles(
        '5-1',
        hc: hc,
      ).singleWhere((b) => b.trainers.single.id == 38);
      expect(clair.format, hc ? 'double' : 'single');
      expect(
        battles('5-1', hc: hc).where((b) => b.trainers.single.id == 74),
        hasLength(1),
      );
    }
  });

  test('Elite Four random alternatives are grouped; Champion changes selection after HOF', () {
    for (final area in ['1-75', '1-76', '1-77', '1-78']) {
      expect(groups(area), hasLength(1));
      expect(groups(area).single.conditions, [
        'Random battle — one of 2 teams',
      ]);
      expect(groups(area).single.battles, hasLength(2));
    }
    final champion = groups('1-79');
    expect(
      champion.where((g) => g.conditions.any((s) => s.contains('starter'))),
      hasLength(3),
    );
    final postgame = champion.singleWhere(
      (g) => g.conditions.contains('After Hall of Fame'),
    );
    expect(postgame.conditions, contains('Random battle — one of 3 teams'));
    expect(postgame.battles, hasLength(3));
  });

  test('additional sprite assets survive import and the complete business payload round trip', () {
    final payload = trainerAuditPayload();
    final assets = payload['assets'];
    // This audit subset has Gouging Fire's PNGs but omits Iron Boulder.
    // Reuse those PNGs as test bytes for an extra asset ID, independently
    // of whether that species belongs to the trainer subset.
    for (final kind in ['pokemon', 'shinyPokemon']) {
      assets[kind]['1373'] = assets[kind]['1374'];
    }
    withRequiredSections(payload);
    data = catalogOf(payload);
    catalog = AreaTrainerCatalog(data);
    final restored = DexData.fromJson(data.source.json, data.source.sprites);
    for (final id in ['1373', '1374']) {
      expect(data.sprites, contains(id));
      final normal = base64Decode(
        (assets['pokemon'][id] as String).split(',').last,
      );
      final shiny = base64Decode(
        (assets['shinyPokemon'][id] as String).split(',').last,
      );
      expect(normal, isNotEmpty);
      expect(shiny, isNotEmpty);
      expect(data.sprites[id]!.image, orderedEquals(normal));
      expect(data.sprites[id]!.shiny, orderedEquals(shiny));
      expect(restored.sprites[id]!.image, orderedEquals(normal));
      expect(restored.sprites[id]!.shiny, orderedEquals(shiny));
    }
    final before = jsonEncode(data.source.json);
    expect(jsonEncode(restored.source.json), before);
    for (final area in data.areas) {
      catalog.groupsForArea(area, mode: GameMode.normal);
    }
    expect(jsonEncode(data.source.json), before);
  });
}
