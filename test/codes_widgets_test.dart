import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/router/router.dart';
import 'package:radicaldex/screens/categories/codes.dart';
import 'package:radicaldex/services/code_catalog.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/custom_drawer.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/widgets/trainer_pokemon_card.dart';

import 'support/fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/models/display_options.dart';

import 'support/catalog_builder.dart';

void main() {
  final fullPath = Platform.environment['RADICALDEX_CATALOG_JSON'];
  test(
    'the full catalog has 18 monotype teams and all fixed mystery gifts',
    () {
      final data = publishedCatalog(fullPath!);
      final catalog = CodeCatalog(data);
      expect(catalog.monotypeTeams, hasLength(18));
      expect(
        catalog.monotypeTeams.map((team) => team.code),
        containsAll(['Bug', 'Ice']),
      );
      expect(
        catalog.monotypeTeams.every(
          (team) => team.quantity == 6 && team.level == 5,
        ),
        isTrue,
      );
      expect(catalog.mysteryGifts, hasLength(20));
      // Cheat codes come from the catalog: five at the TV, five New Game+.
      expect(catalog.cheats.map((cheat) => cheat.code), [
        'DexAll',
        'Woyaopp',
        'SO2Toxic',
        'TeamPreview',
        'EZCatch',
        'Shiny',
        'Seviian',
        'Random6',
        'Puzzle',
        'Mega',
      ]);
      expect(catalog.cheats.where((cheat) => cheat.newGamePlus), hasLength(5));
      expect(catalog.caseSensitive, isTrue);
      expect(catalog.giftsOncePerSave, isTrue);
      final hoOh = catalog.mysteryGifts.singleWhere(
        (gift) => gift.code == 'RXIIqgh29',
      );
      expect(hoOh.encounter.notes, contains('Ability: Phoenix Down'));
    },
    skip: fullPath == null
        ? 'Set RADICALDEX_CATALOG_JSON to the complete data.json.'
        : false,
  );

  testWidgets(
    'Other expands to Codes, shows the sections in order and copies the exact code',
    (tester) async {
      final directory = (await tester.runAsync(() async {
        final path = await Directory.systemTemp.createTemp('radicaldex_codes_');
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

      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = call.arguments['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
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
      expect(
        find.descendant(of: drawer, matching: find.text('Codes')),
        findsNothing,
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
      final codes = find.descendant(of: drawer, matching: find.text('Codes'));
      await tester.scrollUntilVisible(codes, 96, scrollable: drawerScroll);
      // The notice under the drawer list can hide a built entry.
      await tester.ensureVisible(codes);
      await tester.pumpAndSettle();
      await tester.tap(codes);
      await tester.pumpAndSettle();
      final page = find.byType(CodesPage);
      expect(page, findsOneWidget);
      expect(Settings.lastCategory, DexCategories.codes);
      expect(find.text('Cheat Codes'), findsOneWidget);
      expect(find.text('DexAll'), findsOneWidget);

      final scroll = find.descendant(
        of: page,
        matching: find.byType(Scrollable),
      );
      Future<void> reveal(Finder target) async {
        await tester.scrollUntilVisible(target, 200, scrollable: scroll);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
      }

      await reveal(find.text('Random Monotype Teams'));
      final bug = find.byWidgetPredicate(
        (widget) => widget is TrainerMoveTypeIcon && widget.type == 'Bug',
      );
      await reveal(bug);
      expect(find.text('6 random Pokémon · Lv. 5'), findsWidgets);
      await reveal(find.text('Mystery Gifts'));
      final giftCode = find.byTooltip('Copy ELGzsFeJATlE');
      await reveal(giftCode);
      await tester.tap(giftCode);
      await tester.pumpAndSettle();
      expect(copied, 'ELGzsFeJATlE');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
