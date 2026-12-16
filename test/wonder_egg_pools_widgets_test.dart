import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/router/router.dart';
import 'package:radicaldex/screens/categories/wonder_egg_pools.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/pokemon_acquisitions.dart';
import 'package:radicaldex/services/wonder_egg_pools.dart';
import 'package:radicaldex/widgets/custom_drawer.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/models/display_options.dart';

import 'support/catalog_builder.dart';

void main() {
  final fullPath = Platform.environment['RADICALDEX_CATALOG_JSON'];
  test(
    'only the four egg tables are listed and repeated slots remain one species',
    () {
      final data = publishedCatalog(fullPath!);
      final pools = WonderEggPool.read(data);
      expect(
        {for (final pool in pools) pool.id: pool.speciesIds.length},
        {'pewter': 257, 'cerulean': 338, 'hisui': 16, 'paldean': 42},
      );
      expect(
        PokemonAcquisitions(data).eggPoolsFor(325).map((pool) => pool.id),
        ['cerulean'],
      );
      expect(
        PokemonAcquisitions(data).eggPoolsFor(1200).map((pool) => pool.id),
        isNot(contains('sevii')),
      );
    },
    skip: fullPath == null
        ? 'Set RADICALDEX_CATALOG_JSON to data.json.'
        : false,
  );

  testWidgets(
    'Other opens the four fixed buttons and the Pokédex search filters the selected pool',
    (tester) async {
      final directory = (await tester.runAsync(() async {
        final path = await Directory.systemTemp.createTemp('radicaldex_eggs_');
        Hive.init(path.path);
        await Hive.openBox<bool>(CaughtPokemon.boxName, bytes: Uint8List(0));
        await Hive.openBox<bool>(
          CaughtPokemon.shinyBoxName,
          bytes: Uint8List(0),
        );
        await Hive.openBox<String>(Settings.boxName, bytes: Uint8List(0));
        return path;
      }))!;
      addTearDown(() async {
        await Hive.close();
        await directory.delete(recursive: true);
      });
      final store = CatalogStore();
      await store.setDexData(sourceFixture());
      await store.markCurrentRevision();
      final router = AppRouter().router;
      addTearDown(router.dispose);
      await tester.binding.setSurfaceSize(const Size(320, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: CustomThemeData.data,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      final drawer = find.byType(CustomDrawer);
      final drawerScroll = find.descendant(
        of: drawer,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Other'),
        96,
        scrollable: drawerScroll,
      );
      // The notice under the drawer list can hide a built entry.
      await tester.ensureVisible(find.text('Other'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();
      final drawerEntry = find.descendant(
        of: drawer,
        matching: find.text('Wonder Egg Pools'),
      );
      await tester.scrollUntilVisible(
        drawerEntry,
        96,
        scrollable: drawerScroll,
      );
      // The notice under the list can hide an entry that is built but not
      // yet inside the visible part of the list.
      await tester.ensureVisible(drawerEntry);
      await tester.pumpAndSettle();
      await tester.tap(drawerEntry);
      await tester.pumpAndSettle();
      final page = find.byType(WonderEggPoolsPage);
      expect(page, findsOneWidget);
      expect(
        find.descendant(of: page, matching: find.byType(OutlinedButton)),
        findsNWidgets(4),
      );
      expect(Settings.lastCategory, DexCategories.wonderEggPools);

      Finder button(String id) => find.byKey(ValueKey(('wonder-egg-pool', id)));
      final top = tester.getTopLeft(button('pewter'));
      final list = find.descendant(of: page, matching: find.byType(Scrollable));
      final firstPokemon = find.byType(PokemonTile).first;
      final firstId = tester.widget<PokemonTile>(firstPokemon).species.id;
      await tester.drag(list, const Offset(0, -460));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(button('pewter')), top);
      expect(
        tester.widget<PokemonTile>(firstPokemon).species.id,
        isNot(firstId),
      );

      await tester.tap(find.byType(FloatingActionButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      final search = find.byType(TextField);
      await tester.tap(button('paldean'));
      await tester.pumpAndSettle();
      await tester.enterText(search, 'aRChEn');
      await tester.pumpAndSettle();
      expect(find.byType(PokemonTile), findsNothing);
      await tester.tap(button('pewter'));
      await tester.pumpAndSettle();
      expect(find.byType(PokemonTile), findsOneWidget);
      expect(tester.widget<PokemonTile>(firstPokemon).species.name, 'Archen');

      await tester.enterText(search, '566');
      await tester.pumpAndSettle();
      expect(tester.widget<PokemonTile>(firstPokemon).species.name, 'Archen');
      unawaited(router.push<void>('/egg-pools/hisui'));
      await tester.pumpAndSettle();
      expect(find.byType(WonderEggPoolsPage), findsOneWidget);
      expect(
        tester.widget<PokemonTile>(firstPokemon).species.name,
        'Teddiursa',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
