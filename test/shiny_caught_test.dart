import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/models/dex_sprites.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/species_color.dart';

import 'dart:typed_data';

import 'support/ability_fixture.dart';

void main() {
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_shiny_');
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
  });

  setUp(() async {
    await Hive.box<bool>(CaughtPokemon.boxName).clear();
    await Hive.box<bool>(CaughtPokemon.shinyBoxName).clear();
    await Hive.box<String>(Settings.boxName).clear();
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('the shiny star and the caught mark are independent', (
    tester,
  ) async {
    final data = abilityFixture();
    final species = data.species[1]!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PokemonTile(
            species: species,
            sprites: data.sprites,
            types: data.types,
            spriteFadeDuration: Duration.zero,
          ),
        ),
      ),
    );
    await tester.pump();

    await _tapAndSave(tester, find.byIcon(Icons.star_border));
    expect(CaughtPokemon().isShiny(species.id), isTrue);
    expect(CaughtPokemon().isCaught(species.id), isFalse);
    expect(find.byIcon(Icons.circle_outlined), findsOneWidget);

    await _tapAndSave(tester, find.byIcon(Icons.circle_outlined));
    expect(CaughtPokemon().isCaught(species.id), isTrue);
    await _tapAndSave(tester, find.byIcon(Icons.check_circle));
    expect(CaughtPokemon().isCaught(species.id), isFalse);
    expect(CaughtPokemon().isShiny(species.id), isTrue);
    expect(find.byIcon(Icons.star), findsOneWidget);
  });

  testWidgets('the tile follows a change made from another screen', (
    tester,
  ) async {
    final data = abilityFixture();
    final species = data.species[1]!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PokemonTile(
            species: species,
            sprites: data.sprites,
            types: data.types,
            spriteFadeDuration: Duration.zero,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.circle_outlined), findsOneWidget);

    await tester.runAsync(() async {
      await CaughtPokemon().setCaught(species.id, true);
      await CaughtPokemon().setShiny(species.id, true);
    });
    await tester.pump();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);
  });

  test('a shiny sprite uses its own color', () {
    const grass = Color(0xFF7AC74C);
    final both = DexSprites(
      image: Uint8List(0),
      shiny: Uint8List(0),
      color: 0xFF102030,
      shinyColor: 0xFF405060,
    );
    expect(speciesColor(both, grass), const Color(0xFF102030));
    expect(speciesColor(both, grass, shiny: true), const Color(0xFF405060));
    expect(speciesColor(null, grass, shiny: true), grass);
  });

  test('the shiny choice and the caught mark are independent', () async {
    await CaughtPokemon().setShiny(7, true);
    expect(CaughtPokemon().isShiny(7), isTrue);
    expect(CaughtPokemon().isCaught(7), isFalse);
    await CaughtPokemon().setCaught(7, true);
    await CaughtPokemon().setShiny(7, false);
    expect(CaughtPokemon().isShiny(7), isFalse);
    expect(CaughtPokemon().isCaught(7), isTrue);
  });
}

/// Taps [target] and lets the Hive writes it starts finish outside fake time.
Future<void> _tapAndSave(WidgetTester tester, Finder target) async {
  await tester.runAsync(() async {
    await tester.tap(target);
    await Hive.box<bool>(CaughtPokemon.boxName).flush();
    await Hive.box<bool>(CaughtPokemon.shinyBoxName).flush();
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}
