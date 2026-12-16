import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/screens/pokemon/pokemon_info_page.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/pokemon_evolution_tile.dart';
import 'package:radicaldex/widgets/custom_modal.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/pokemon_sources_fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_sources_');
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
    CatalogStore().useMemoryCatalog();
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
  Future<void> mount(WidgetTester tester, DexData data, int id) async {
    await tester.runAsync(() => CatalogStore().setDexData(data));
    await tester.binding.setSurfaceSize(const Size(600, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: PokemonInfoPage(
              data: data,
              species: data.species[id]!,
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
        GoRoute(
          path: '/pokemons/:id',
          builder: (_, state) =>
              Scaffold(body: Text('Opened ${state.pathParameters['id']}')),
        ),
        GoRoute(
          path: '/egg-pools/:id',
          builder: (_, state) =>
              Scaffold(body: Text('Pool ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: CustomThemeData.data, routerConfig: router),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      180,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 100,
    );
    await Scrollable.ensureVisible(tester.element(target), alignment: .5);
    await tester.pumpAndSettle();
  }

  testWidgets('Breeding opens the parent Pokemon', (tester) async {
    await mount(tester, pokemonSourcesFixture(), 542);
    final row = find.byKey(const ValueKey(('pokemon-breeding', 543)));
    await reveal(tester, row);
    expect(find.text('From Manaphy'), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Opened 543'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Egg Pool opens its own pool', (tester) async {
    await mount(tester, pokemonSourcesFixture(), 1);
    final row = find.byKey(const ValueKey(('pokemon-egg-pool', 'pewter')));
    await reveal(tester, row);
    expect(find.text('Pewter Wonder Egg'), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Pool pewter'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'female Unfezant keeps its own sprite identity in the common chain',
    (tester) async {
      await mount(tester, pokemonSourcesFixture(), 703);
      await reveal(
        tester,
        find.byKey(const ValueKey(('evolution-method', 574))),
      );
      final ids = tester
          .widgetList<PokemonEvolutionTile>(find.byType(PokemonEvolutionTile))
          .map((t) => t.species.id);
      expect(ids, contains(572));
      expect(ids, contains(703));
      expect(ids, isNot(contains(574)));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'held items open the item sheet and are hidden when Hardcore blocks them',
    (tester) async {
      await mount(tester, pokemonSourcesFixture(), 478);
      final item = find.byKey(const ValueKey(('pokemon-held-item', 703)));
      await reveal(tester, item);
      await tester.tap(item);
      await tester.pumpAndSettle();
      expect(find.byType(CustomModal), findsOneWidget);
      Navigator.of(tester.element(find.byType(CustomModal))).pop();
      await tester.pumpAndSettle();
      await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
      await tester.pumpAndSettle();
      expect(item, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
