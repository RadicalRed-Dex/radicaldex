import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/display_options.dart';
import 'package:radicaldex/router/router.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/fixture.dart';

void main() {
  Future<void> openHome(WidgetTester tester, DexCategories category) async {
    final directory = (await tester.runAsync(() async {
      final path = await Directory.systemTemp.createTemp('radicaldex_home_');
      Hive.init(path.path);
      await Hive.openBox<bool>(CaughtPokemon.boxName, bytes: Uint8List(0));
      await Hive.openBox<bool>(CaughtPokemon.shinyBoxName, bytes: Uint8List(0));
      await Hive.openBox<String>(Settings.boxName, bytes: Uint8List(0));
      return path;
    }))!;
    addTearDown(() async {
      await Hive.close();
      await directory.delete(recursive: true);
    });
    await Settings.setLastCategory(category);
    final store = CatalogStore();
    await store.setDexData(sourceFixture());
    await store.markCurrentRevision();
    final router = AppRouter().router;
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(routerConfig: router, theme: CustomThemeData.data),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the system back button clears the search before leaving', (
    tester,
  ) async {
    await openHome(tester, DexCategories.pokedex);
    final all = tester.widgetList(find.byType(PokemonTile)).length;
    expect(all, greaterThan(1));

    await tester.tap(find.byType(FloatingActionButton).first);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.search), findsOneWidget);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
      isTrue,
    );
    final name = tester.widget<PokemonTile>(find.byType(PokemonTile).first);
    await tester.enterText(find.byType(TextField), name.species.name);
    await tester.pumpAndSettle();
    expect(tester.widgetList(find.byType(PokemonTile)).length, lessThan(all));

    // Back closes and clears the search, and the app stays open.
    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(handled, isTrue);
    expect(find.byType(TextField), findsNothing);
    expect(tester.widgetList(find.byType(PokemonTile)).length, all);
  });

  testWidgets('the settings button opens Settings, with Hide not caught', (
    tester,
  ) async {
    await openHome(tester, DexCategories.items);
    expect(find.byIcon(Icons.more_vert), findsNothing);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    final hide = find.byKey(const ValueKey('hide-not-caught-setting'));
    await tester.scrollUntilVisible(hide, 100);
    expect(hide, findsOneWidget);
    expect(Settings.flag(SettingKey.hideNotCaught), isFalse);
    await tester.tap(hide);
    await tester.pumpAndSettle();
    expect(Settings.flag(SettingKey.hideNotCaught), isTrue);
  });

  testWidgets('the sort sheet shows its Apply button without scrolling', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await openHome(tester, DexCategories.pokedex);
    await tester.tap(find.byType(FloatingActionButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sort by...'));
    await tester.pumpAndSettle();
    expect(find.text('Apply').hitTestable(), findsOneWidget);
  });
}
