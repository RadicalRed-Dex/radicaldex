import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/save_file.dart';

import 'support/catalog_builder.dart';
import 'support/save_builder.dart';

// The expected values come from real saves: the summary screen of a
// Hardcore game with Trainer ID 45930 and Secret ID 36901, and the moves it
// learned with the learnset randomizer forced on. The tables are the
// `randomizer` section exported from the Radical Red 4.1 ROM.
DexData _catalog() {
  final payload = emptyPayload();
  payload['randomizer'] = jsonDecode(
    File('test/fixtures/randomizer.json').readAsStringSync(),
  );
  addSpecies(
    payload,
    speciesRow(
      1370,
      'Terapagos-Terastal',
      abilities: [
        [0, 0],
        [81, 3],
      ],
    ),
  );
  addSpecies(
    payload,
    speciesRow(
      1246,
      'Flutter Mane',
      abilities: [
        [0, 0],
        [229, 0],
      ],
    ),
  );
  addSpecies(
    payload,
    speciesRow(
      763,
      'Delphox',
      abilities: [
        [115, 0],
        [66, 0],
      ],
    ),
  );
  payload['abilities'] = {
    for (final (id, names) in [
      (66, ['Blaze']),
      (70, ['Drought']),
      (81, ['Multiscale', 'Blubber Defense', 'Shadow Shield', 'Tera Shell']),
      (92, ['Sheer Force']),
      (115, ['Magic Guard']),
      (169, ['Beads of Ruin']),
      (223, ['Mountaineer']),
      (229, ['Protosynthesis']),
    ])
      '$id': {'id': id, 'names': names, 'description': ''},
  };
  (payload['restrictions'] as Map)['abilities']['replacements'] = {'70': 92};
  return catalogOf(payload);
}

RadicalRedSave _save(List<int> flags, {int tid = 45930, int sid = 36901}) {
  final builder = SaveBuilder()..player('SRI', trainerId: tid, secretId: sid);
  flags.forEach(builder.setFlag);
  return RadicalRedSave.parse(builder.build());
}

void main() {
  final data = _catalog();

  test('no randomizer without a randomizer flag', () {
    expect(SaveRandomizer.of(data, _save([SaveFlags.hardcore])), isNull);
  });

  test('the randomizer of a save is built once and shared', () {
    final save = _save([SaveFlags.hardcore, SaveFlags.learnsetRandomizer]);
    final first = SaveRandomizer.of(data, save);
    expect(SaveRandomizer.of(data, save), same(first));
    final other = SaveRandomizer.of(
      data,
      _save([SaveFlags.hardcore, SaveFlags.learnsetRandomizer]),
    );
    expect(other, isNot(same(first)));
    expect(other!.signature, first!.signature);
  });

  test('level-up moves match the game', () {
    final random = SaveRandomizer.of(
      data,
      _save([SaveFlags.hardcore, SaveFlags.learnsetRandomizer]),
    )!;
    expect(random.moveId(246, 1370), 605); // Ancient Power -> Purify
    expect(random.moveId(227, 1232), 211); // Encore -> Steel Wing
    expect(random.moveId(165, 1232), 165); // Struggle never changes.
    expect(random.speciesId(25), 25); // Species are not randomized.
  });

  test('abilities match the summary screen', () {
    final random = SaveRandomizer.of(
      data,
      _save([SaveFlags.hardcore, SaveFlags.abilityRandomizer]),
    )!;
    expect(random.abilityId(81, 1009), 169); // Lunala: Beads of Ruin
    expect(random.abilityId(115, 763), 223); // Delphox: Mountaineer
    expect(random.abilityId(229, 1246), 70); // Flutter Mane: Drought
    expect(random.abilityId(229, 1246, boss: true), 229);
  });

  test('the summary ability adds the Hardcore replacements and names', () {
    final save = _save([SaveFlags.hardcore, SaveFlags.abilityRandomizer]);
    final otId = save.summary.fullTrainerId;
    ({int abilityId, int nameIndex})? ability(
      int species, {
      bool hidden = true,
    }) => SaveRandomizer.pokemonAbility(
      data,
      save,
      RadicalRedSave.readPokemon(
        SaveBuilder.pokemon(
          speciesId: species,
          otId: otId,
          hiddenAbility: hidden,
        ),
      ),
    );
    // Flutter Mane has no hidden ability: slot 1, Drought, then Sheer Force.
    expect(ability(1246), (abilityId: 92, nameIndex: 0));
    // Delphox's hidden Magic Guard becomes Mountaineer.
    expect(ability(763), (abilityId: 223, nameIndex: 0));
    // Terapagos keeps ability 81, named Tera Shell for this species.
    expect(ability(1370), (abilityId: 81, nameIndex: 3));
  });

  test('starters get the random species', () {
    // Checked in game: with Alola starters, Trainer ID 47194 and Secret ID
    // 63041, the Litten of Oak's Lab is received as a Squirtle.
    final random = SaveRandomizer.of(
      data,
      _save([SaveFlags.speciesRandomizer], tid: 47194, sid: 63041),
    )!;
    expect(random.speciesId(942), 7);
  });

  test('species use the progression pool of the scaled randomizer', () {
    final normal = SaveRandomizer.of(
      data,
      _save([SaveFlags.speciesRandomizer]),
    )!;
    expect(normal.speciesId(1), 1006);
    expect(normal.speciesId(25), 538);
    expect(normal.speciesId(25, boss: true), 25);

    final start = SaveRandomizer.of(
      data,
      _save([SaveFlags.scaledRandomizer], tid: 9568, sid: 42876),
    )!;
    expect(start.speciesPool, hasLength(330));
    expect(start.speciesId(1), 559);
    expect(start.speciesId(16), 23);

    final twoBadges = SaveRandomizer.of(
      data,
      _save([
        SaveFlags.scaledRandomizer,
        SaveFlags.firstBadge,
        SaveFlags.firstBadge + 1,
      ]),
    )!;
    expect(twoBadges.speciesPool, hasLength(569));
    final afterGiovanni = SaveRandomizer.of(
      data,
      _save([
        SaveFlags.scaledRandomizer,
        SaveFlags.firstBadge + 3,
        SaveFlags.giovanni2,
      ]),
    )!;
    expect(afterGiovanni.speciesPool, hasLength(927));
  });

  test('flag 0x930 pauses every randomizer', () {
    final random = SaveRandomizer.of(
      data,
      _save([
        SaveFlags.speciesRandomizer,
        SaveFlags.learnsetRandomizer,
        SaveFlags.abilityRandomizer,
        0x930,
      ]),
    )!;
    expect(random.speciesId(25), 25);
    expect(random.moveId(246, 1370), 246);
    expect(random.abilityId(81, 1009), 81);
  });
}
