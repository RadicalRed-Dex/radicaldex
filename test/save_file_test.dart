import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/save_pokemon.dart';
import 'package:radicaldex/services/save_file.dart';

import 'support/save_builder.dart';

void main() {
  SaveBuilder hardcoreSave() {
    final builder = SaveBuilder()
      ..player('RED', trainerId: 0x844D, secretId: 0xADB7);
    for (final flag in [
      SaveFlags.hardcore,
      SaveFlags.restrictedOrHardcore,
      SaveFlags.mgm,
      SaveFlags.speciesRandomizer,
      SaveFlags.abilityRandomizer,
      SaveFlags.firstBadge,
      SaveFlags.firstBadge + 1,
      SaveFlags.firstBadge + 3,
      SaveFlags.giovanni2,
    ]) {
      builder.setFlag(flag);
    }
    return builder;
  }

  test('reads the name, IDs, modes, randomizers and badges', () {
    final save = RadicalRedSave.parse(hardcoreSave().build());
    final summary = save.summary;
    expect(summary.playerName, 'RED');
    expect(summary.trainerId, 0x844D);
    expect(summary.secretId, 0xADB7);
    expect(summary.fullTrainerId, 0xADB7844D);
    expect(summary.hardcore, isTrue);
    expect(summary.restricted, isFalse);
    expect(summary.easy, isFalse);
    expect(summary.minimalGrinding, isTrue);
    expect(summary.difficulty, 'Hardcore');
    expect(summary.randomizers, ['Species', 'Abilities']);
    expect(summary.badges, [1, 2, 4]);
    expect(summary.giovanni2Defeated, isTrue);
  });

  test('reads flags on both sides of 0x900 and in the second sector', () {
    final builder = SaveBuilder()..player('A', trainerId: 1, secretId: 2);
    // 0x8FF is the last flag of save block 1, 0x900 the first of the
    // extended save, and 0x1034 lies in the tail of sector 4.
    for (final flag in [0x8FF, 0x900, 0x1034, 0x18FF]) {
      builder.setFlag(flag);
    }
    final save = RadicalRedSave.parse(builder.build());
    for (final flag in [0x8FF, 0x900, 0x1034, 0x18FF]) {
      expect(save.isFlagSet(flag), isTrue, reason: 'flag $flag');
    }
    for (final flag in [0x8FE, 0x901, 0x1033, 0x18FE]) {
      expect(save.isFlagSet(flag), isFalse, reason: 'flag $flag');
    }
  });

  test('a new game is Normal without randomizer', () {
    final builder = SaveBuilder()..player('GREEN', trainerId: 7, secretId: 9);
    final summary = RadicalRedSave.parse(builder.build()).summary;
    expect(summary.difficulty, 'Normal');
    expect(summary.randomizers, isEmpty);
    expect(summary.badges, isEmpty);
  });

  test('picks the newest valid slot', () {
    final builder = hardcoreSave();
    expect(RadicalRedSave.parse(builder.build(slotA: 5, slotB: 6)).slot, 1);
    expect(RadicalRedSave.parse(builder.build(slotA: 6, slotB: 5)).slot, 0);
    // The counter wraps around.
    expect(
      RadicalRedSave.parse(builder.build(slotA: 0xFFFFFFFF, slotB: 0)).slot,
      1,
    );
    // A slot with a bad checksum is skipped.
    expect(
      RadicalRedSave.parse(
        builder.build(slotA: 5, slotB: 6, corruptSlotB: true),
      ).slot,
      0,
    );
  });

  test('accepts the 16 extra bytes some emulators write', () {
    final flash = hardcoreSave().build();
    final longer = Uint8List(flash.length + 0x10)..setAll(0, flash);
    expect(RadicalRedSave.parse(longer).summary.playerName, 'RED');
  });

  test('refuses other files with a readable message', () {
    expect(
      () => RadicalRedSave.parse(
        Uint8List(RadicalRedSave.flashSize)..fillRange(0, 0x20000, 0xFF),
      ),
      throwsA(
        isA<SaveFormatException>().having(
          (e) => e.message,
          'message',
          contains('empty'),
        ),
      ),
    );
    expect(
      () => RadicalRedSave.parse(Uint8List(1000)),
      throwsA(isA<SaveFormatException>()),
    );
    expect(
      () => RadicalRedSave.parse(Uint8List(RadicalRedSave.flashSize)),
      throwsA(isA<SaveFormatException>()),
    );
    expect(
      () => RadicalRedSave.parse(hardcoreSave().build(slotA: 4, slotB: 4)),
      throwsA(isA<SaveFormatException>()),
    );
  });

  test('decodes accented and special characters', () {
    expect(
      RadicalRedSave.decodeText(
        Uint8List.fromList([0xC6, 0x1B, 0xAB, 0xB5, 0xA1, 0xFF, 0xBB]),
      ),
      'Lé!♂0',
    );
  });

  test('reads the party, the boxes and the bag', () {
    final builder = SaveBuilder()..player('RED', trainerId: 1, secretId: 2);
    builder
      ..party([
        SaveBuilder.pokemon(
          speciesId: 6,
          party: true,
          nickname: 'Fire',
          personality: 27,
          otId: 0x00020001,
          heldItemId: 44,
          experience: 125000,
          moveIds: [53, 19, 0, 0],
          ivs: [31, 30, 29, 28, 27, 26],
          evs: [252, 0, 4, 252, 0, 0],
          hiddenAbility: true,
          level: 50,
        ),
      ])
      ..boxPokemon(
        0,
        0,
        SaveBuilder.pokemon(speciesId: 25, moveIds: [85, 1023, 512, 1]),
      )
      ..boxPokemon(19, 29, SaveBuilder.pokemon(speciesId: 19))
      ..boxPokemon(22, 5, SaveBuilder.pokemon(speciesId: 22))
      ..boxPokemon(24, 7, SaveBuilder.pokemon(speciesId: 24, egg: true))
      ..boxName(0, 'Start')
      ..boxName(14, 'Fifteen')
      ..boxName(24, 'Last')
      ..bagItem(BagPocket.items, 0, 13, 8)
      ..bagItem(BagPocket.items, 449, 72, 99)
      ..bagItem(BagPocket.berries, 3, 149, 2);
    final save = RadicalRedSave.parse(builder.build());

    final party = save.party.single;
    expect(party.speciesId, 6);
    expect(party.nickname, 'Fire');
    expect(party.level, 50);
    expect(party.heldItemId, 44);
    expect(party.moveIds, [53, 19, 0, 0]);
    expect(party.pp, [10, 11, 12, 13]);
    expect(party.ivs, [31, 30, 29, 28, 27, 26]);
    expect(party.evs, [252, 0, 4, 252, 0, 0]);
    expect(party.natureId, 2);
    expect(party.hasHiddenAbility, isTrue);
    expect(party.abilitySlot, 0);
    expect(party.originalTrainerName, 'OT');
    expect(party.isShiny, isFalse);
    // A personality equal to the trainer ID is shiny.
    expect(
      RadicalRedSave.readPokemon(
        SaveBuilder.pokemon(
          speciesId: 1,
          personality: 0x1234ABCD,
          otId: 0x1234ABCD,
        ),
      ).isShiny,
      isTrue,
    );

    final boxes = save.boxes;
    expect(boxes, hasLength(25));
    expect(boxes[0].slots.first?.moveIds, [85, 1023, 512, 1]);
    expect(boxes[0].slots.first?.level, isNull);
    expect(boxes[19].slots[29]?.speciesId, 19);
    expect(boxes[22].slots[5]?.speciesId, 22);
    expect(boxes[24].slots[7]?.isEgg, isTrue);
    expect(boxes.expand((b) => b.pokemon), hasLength(4));
    expect(
      [boxes[0].name, boxes[1].name, boxes[14].name, boxes[24].name],
      ['Start', 'Box 2', 'Fifteen', 'Last'],
    );

    expect(save.bag[BagPocket.items], [
      (itemId: 13, quantity: 8),
      (itemId: 72, quantity: 99),
    ]);
    expect(save.bag[BagPocket.berries], [(itemId: 149, quantity: 2)]);
    expect(save.bag[BagPocket.keyItems], isEmpty);
  });

  test('computes the level of boxed Pokémon from experience', () {
    int? level(int exp, String rate) =>
        SavePokemon.levelFromExperience(exp, rate);
    expect(level(0, 'mediumFast'), 1);
    expect(level(124999, 'mediumFast'), 49);
    expect(level(125000, 'mediumFast'), 50);
    expect(level(767690, 'slow'), 85);
    expect(level(1000000, 'mediumFast'), 100);
    expect(level(559, 'mediumSlow'), 9);
    expect(level(560, 'mediumSlow'), 10);
    expect(level(600000, 'erratic'), 100);
    expect(level(1640000, 'fluctuating'), 100);
    expect(level(10, 'unknown'), isNull);
  });

  test('reads money, Battle Simulator, Pokédex and defeated trainers', () {
    final builder = SaveBuilder()
      ..money(1391024, key: 0x12345678)
      ..variable(0x513F, 125)
      ..variable(0x5135, 3)
      ..variable(0x5134, 10)
      ..variable(0x5136, 14)
      ..pokedex(1)
      ..pokedex(25, caught: true)
      ..pokedex(1025, caught: true)
      ..setFlag(SaveFlags.firstTrainer + 414)
      ..setFlag(SaveFlags.firstTrainer + 742);
    // Bits past 1025 exist in edited saves; they are ignored.
    builder.sb1[0x310 + 1025 ~/ 8] |= 1 << (1025 % 8);
    final save = RadicalRedSave.parse(builder.build());
    expect(save.money, 1391024);
    expect(save.battleSimulator, (
      battlePoints: 125,
      currentStreak: 3,
      bestNormalStreak: 10,
      bestHardcoreStreak: 14,
    ));
    expect(save.pokedexSeen, {1, 25, 1025});
    expect(save.pokedexCaught, {25, 1025});
    expect(save.defeatedTrainerIds, [414, 742]);
    expect(save.isTrainerDefeated(415), isFalse);
    expect(save.hallOfFame, isNull);
  });

  test('reads the Hall of Fame teams, oldest first', () {
    final builder = SaveBuilder();
    builder.hallOfFame
      ..add([(1370, 85, 'Terapagos'), (763, 85, 'Delphox')])
      // The 27th team straddles sectors 28 and 29.
      ..addAll(List.generate(26, (i) => [(25, 50 + i, 'Pika')]));
    final teams = RadicalRedSave.parse(builder.build()).hallOfFame!;
    expect(teams, hasLength(27));
    expect(
      [for (final p in teams.first) (p.speciesId, p.level, p.nickname)],
      [(1370, 85, 'Terapagos'), (763, 85, 'Delphox')],
    );
    expect(teams.last.single.level, 75);
  });
}
