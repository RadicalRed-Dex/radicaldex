import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/screens/pokemon/pokemon_info_page.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/pokemon_evolution_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

import 'support/catalog_builder.dart';

/// Evolution chains written from the catalog rules, on the complete data.json.
void main() {
  final fullPath = Platform.environment['RADICALDEX_CATALOG_JSON'];
  late Directory directory;
  late DexData data;
  setUpAll(() async {
    if (fullPath == null) return;
    directory = await Directory.systemTemp.createTemp('radicaldex_typed_');
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
    CatalogStore().useMemoryCatalog();
    data = publishedCatalog(fullPath);
  });
  tearDownAll(() async {
    if (fullPath == null) return;
    await Hive.close();
    await directory.delete(recursive: true);
  });

  int id(String name) =>
      data.species.values.firstWhere((s) => s.name == name).id;

  Future<void> mount(WidgetTester tester, String name) async {
    await tester.binding.setSurfaceSize(const Size(600, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: PokemonInfoPage(
              data: data,
              species: data.species[id(name)]!,
              colors: const [
                Colors.black,
                Colors.blueGrey,
                Colors.lightBlue,
                Colors.cyan,
                Colors.white,
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: CustomThemeData.data, routerConfig: router),
    );
    await tester.pumpAndSettle();
  }

  // Needs the complete catalog: set RADICALDEX_CATALOG_JSON to data.json.
  final skip = fullPath == null;

  testWidgets('Arceus lists its typed forms with their plate or Z-Crystal', (
    tester,
  ) async {
    await mount(tester, 'Arceus-Fighting');
    expect(find.text('Give Fist Plate\nor Fightinium Z'), findsOneWidget);
    expect(find.byType(PokemonEvolutionTile), findsNWidgets(18));
    expect(tester.takeException(), isNull);
  }, skip: skip);

  testWidgets('Type: Null shows Silvally then its forms in rows', (
    tester,
  ) async {
    await mount(tester, 'Type: Null');
    expect(find.text('Friendship'), findsOneWidget);
    expect(find.text('Give Fight Mem.'), findsOneWidget);
    expect(find.byType(PokemonEvolutionTile), findsNWidgets(19));
    expect(tester.takeException(), isNull);
  }, skip: skip);

  testWidgets('evolution texts come from the rule requirements', (
    tester,
  ) async {
    await mount(tester, 'Rockruff');
    expect(find.text('Lv. 25 (Day)'), findsOneWidget);
    expect(find.text('Lv. 25 (Dusk)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, skip: skip);

  testWidgets('a gender requirement is shown with the item', (tester) async {
    await mount(tester, 'Kirlia');
    expect(find.text('Dawn Stone (Male)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, skip: skip);
}
