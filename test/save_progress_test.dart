import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/services/imported_save.dart';
import 'package:radicaldex/services/save_file.dart';
import 'package:radicaldex/services/save_progress.dart';
import 'package:radicaldex/services/settings.dart';

import 'support/catalog_builder.dart';
import 'support/save_builder.dart';

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_progress_');
    Hive.init(directory.path);
    await Hive.openBox<String>(Settings.boxName);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    final payload = emptyPayload();
    addSpecies(payload, speciesRow(1, 'Seen', dexId: 1));
    addSpecies(payload, speciesRow(2, 'Caught', dexId: 2));
    addSpecies(payload, speciesRow(3, 'Unseen', dexId: 3));
    // A form shares the Pokédex bit of its species.
    addSpecies(payload, speciesRow(1300, 'Caught Form', dexId: 2));
    CatalogStore().useMemoryCatalog(catalogOf(payload));
  });
  setUp(() async {
    await Hive.box<String>(Settings.boxName).clear();
    await Hive.box<bool>(CaughtPokemon.boxName).clear();
    await Hive.box<bool>(CaughtPokemon.shinyBoxName).clear();
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> import() => ImportedSave.import(
    (SaveBuilder()
          ..pokedex(1)
          ..pokedex(2, caught: true)
          ..setFlag(SaveFlags.firstTrainer + 414))
        .build(),
    'test.sav',
  );

  test('without a save, the manual marks and Hide not caught apply', () async {
    final caught = CaughtPokemon();
    expect(caught.spriteVisibility(1), SpriteVisibility.shown);
    await Settings.setFlag(SettingKey.hideNotCaught, true);
    expect(caught.spriteVisibility(1), SpriteVisibility.silhouette);
    await caught.setCaught(1, true);
    expect(caught.spriteVisibility(1), SpriteVisibility.shown);
    expect(SaveProgress.isTrainerDefeated(414), isFalse);
  });

  test('the save marks caught and defeated trainers', () async {
    await import();
    final caught = CaughtPokemon();
    expect(caught.isCaught(2), isTrue);
    expect(caught.isCaught(1300), isTrue);
    expect(caught.isCaught(1), isFalse);
    // Without Hide not caught, every sprite is shown.
    expect(caught.spriteVisibility(1), SpriteVisibility.shown);
    expect(caught.spriteVisibility(3), SpriteVisibility.shown);
    // With it: caught and seen shown, never seen a silhouette.
    await Settings.setFlag(SettingKey.hideNotCaught, true);
    expect(caught.spriteVisibility(2), SpriteVisibility.shown);
    expect(caught.spriteVisibility(1), SpriteVisibility.shown);
    expect(caught.spriteVisibility(3), SpriteVisibility.silhouette);
    expect(SaveProgress.isTrainerDefeated(414), isTrue);
    expect(SaveProgress.isTrainerDefeated(415), isFalse);

    // The switch turns the save's progress off.
    await SaveProgress.setApply(false);
    expect(caught.isCaught(2), isFalse);
    expect(caught.spriteVisibility(2), SpriteVisibility.silhouette);
    expect(caught.spriteVisibility(1), SpriteVisibility.silhouette);
    expect(SaveProgress.isTrainerDefeated(414), isFalse);
  });
}
