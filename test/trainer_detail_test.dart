import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/trainer_detail.dart';
import 'package:radicaldex/services/trainer_dex.dart';

import 'support/trainer_dex_fixture.dart';

TrainerDexEntry seedFor(DexData data, int trainer, {bool hardcore = true}) =>
    TrainerDexCatalog.fromData(
      data,
      mode: GameMode.of(hardcore: hardcore),
    ).entries.firstWhere((entry) => entry.battle.trainers.first.id == trainer);

void main() {
  late DexData data;

  setUpAll(() => data = trainerDexFixture());

  test('Brock switches between the right fight and mode without losing the opening tile', () {
    final details = TrainerDetailCatalog(
      data,
      seedFor(data, 56),
      mode: GameMode.hardcore,
    );
    expect(details.fights.map((fight) => fight.label), [
      'First battle',
      'Rematch 1',
    ]);
    expect(details.initial?.forMode(true).battle.trainers.first.id, 56);
    expect(
      details.fights.first.forMode(false).battle.trainers.first.pokemon,
      hasLength(4),
    );
    expect(
      details.fights.first.forMode(true).battle.trainers.first.pokemon,
      hasLength(6),
    );
    expect(
      trainerBattleLines(
        data,
        details.initial!.forMode(true).battle,
        sequence: false,
      ),
      containsAll(['Sandstorm', 'super-effective damage reduced by 33%']),
    );
  });

  test('the first Route 22 rival fight groups three starters separately from the return visit', () {
    final details = TrainerDetailCatalog(
      data,
      seedFor(data, 331),
      mode: GameMode.hardcore,
    );
    expect(details.selectionLabel, 'Your starter');
    expect(details.fights.map((fight) => fight.label).toSet(), {
      'Fire',
      'Water',
      'Grass',
    });
    expect(details.initial?.forMode(true).battle.trainers.first.id, 331);
    expect(details.fights.map((fight) => fight.entry.stageId).toSet(), {0});
  });

  test(
    'Lorelei keeps both random teams and their separate Hardcore weather',
    () {
      final details = TrainerDetailCatalog(
        data,
        seedFor(data, 78),
        mode: GameMode.hardcore,
      );
      expect(details.selectionLabel, 'Random team');
      expect(details.fights.map((fight) => fight.label), ['Team 1', 'Team 2']);
      final effects = details.fights.map(
        (fight) => trainerBattleLines(
          data,
          fight.forMode(true).battle,
          sequence: false,
        ),
      );
      expect(
        effects,
        containsAll([
          contains('Permanent Snow'),
          contains('Permanent Primordial Sea'),
        ]),
      );
    },
  );

  test('Giovanni retains Lance and the correct effects per mode, while Oak retains both rounds', () {
    final details = TrainerDetailCatalog(
      data,
      seedFor(data, 69),
      mode: GameMode.hardcore,
    );
    final hardcore = details.initial!.forMode(true).battle;
    final normal = details.initial!.forMode(false).battle;
    expect(hardcore.trainers.singleWhere((t) => t.isPartner).id, 39);
    final hardcoreEffects = trainerBattleLines(data, hardcore, sequence: false);
    expect(hardcoreEffects, contains('Double Battle with Lance'));
    expect(hardcoreEffects, contains('Permanent Psychic Terrain'));
    expect(hardcoreEffects.any((line) => line.contains('on fainting')), isTrue);
    expect(
      trainerBattleLines(data, normal, sequence: false),
      isNot(contains('Permanent Psychic Terrain')),
    );

    final oak = TrainerDetailCatalog(
      data,
      seedFor(data, 200),
      mode: GameMode.hardcore,
    );
    expect(
      oak.initial!
          .forMode(true)
          .battle
          .sequence
          .map((b) => b.trainers.first.id),
      [200, 210],
    );
  });

  test('actual combat stats use the fixed level and retain explicit NPC moves in HC', () {
    final entry = seedFor(data, 414);
    final pokemon = TrainerPokemonDetails(
      data,
      entry.battle.trainers.first.pokemon.first,
      cap: 16,
      postGame: false,
    );
    expect(pokemon.level, 13);
    expect(pokemon.moves.map((move) => move.name), contains('Toxic'));
    expect(pokemon.item?.name, 'Berry Juice');
    expect(pokemon.abilities.single.name, 'Sand Stream');
    expect(pokemon.stats, {
      'hp': 44,
      'attack': 27,
      'defense': 29,
      'specialAttack': 12,
      'specialDefense': 20,
      'speed': 17,
    });
  });

  test('levels at the cap include the pre-Hall-of-Fame correction', () {
    const member = AreaTrainerPokemon(502, {
      'kind': 'playerPartyMaximum',
      'adjustment': -2,
      'beforeHallOfFameAdjustment': -2,
    });
    final before = TrainerPokemonDetails(
      data,
      member,
      cap: 27,
      postGame: false,
    );
    final after = TrainerPokemonDetails(data, member, cap: 100, postGame: true);
    expect(before.level, 23);
    expect(before.statsLevelLabel, 'Cap − 4 · Lv. 23');
    expect(after.level, 98);
    expect(before.stats, isEmpty);
  });
}
