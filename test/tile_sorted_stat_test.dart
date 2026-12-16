import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/display_options.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';

import 'support/ability_fixture.dart';

void main() {
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_stat_');
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('every stat sort has a label and a value, the others have none', () {
    final species = abilityFixture().species[1]!;
    for (final type in SortType.values) {
      final isStat = type != SortType.id && type != SortType.alphabet;
      expect(type.statLabel != null, isStat, reason: type.name);
      expect(type.statOf(species) != null, isStat, reason: type.name);
    }
    expect(SortType.hp.statOf(species), species.stats.hp);
    expect(SortType.speed.statOf(species), species.stats.spe);
    expect(SortType.total.statOf(species), species.stats.total);
  });

  for (final width in const [411.0, 360.0]) {
    testWidgets('a stat sort shows the stat in place of the number at '
        '$width dp', (tester) async {
      tester.view.physicalSize = Size(width * 3, 800 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final data = abilityFixture();
      final species = data.species[1]!;

      Future<void> show(SortType? stat) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PokemonTile(
                key: ValueKey(stat),
                species: species,
                sprites: data.sprites,
                types: data.types,
                spriteFadeDuration: Duration.zero,
                shownStat: stat,
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await show(null);
      expect(find.text('#${species.dexIDs}'), findsOneWidget);
      expect(find.byKey(const ValueKey('pokemonTileStat')), findsNothing);

      await show(SortType.attack);
      expect(find.text('#${species.dexIDs}'), findsNothing);
      expect(
        find.text('ATTACK ${species.stats.atk}', findRichText: true),
        findsOneWidget,
      );

      await show(SortType.total);
      expect(
        find.text('TOTAL ${species.stats.total}', findRichText: true),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
