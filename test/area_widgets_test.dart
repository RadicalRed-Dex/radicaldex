import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/screens/area_page.dart';
import 'package:radicaldex/screens/categories/areadex.dart';
import 'package:radicaldex/screens/pokemon/pokemon_info_page.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/area_pokemon_tile.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/custom_modal.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/move_modal.dart';
import 'package:radicaldex/widgets/move_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/area_fixture.dart';
import 'support/catalog_builder.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

void main() {
  late Directory directory;
  late DexData data;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_areas_');
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
    CatalogStore().useMemoryCatalog();
  });
  setUp(() async {
    data = areaFixture();
    await Hive.box<bool>(CaughtPokemon.boxName).clear();
    await Hive.box<bool>(CaughtPokemon.shinyBoxName).clear();
    await Hive.box<String>(Settings.boxName).clear();
    await CatalogStore().setDexData(data);
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<GoRouter> mount(
    WidgetTester tester,
    Widget child, {
    double width = 400,
    double scale = 1,
    ThemeData? theme,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => child),
        GoRoute(
          path: '/areas/:id',
          builder: (_, state) => AreaPage(
            data: data,
            areaIndex: int.parse(state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/pokemons/:id',
          builder: (_, state) => Scaffold(
            body: Text('Pokemon detail ${state.pathParameters['id']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: theme ?? CustomThemeData.data,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets(
    'area cards show unique counts and preserve separate League destinations',
    (tester) async {
      final router = await mount(
        tester,
        Scaffold(body: AreaDexPage(data: data)),
      );
      expect(
        find.text('3 Pokémon · Items · Trainers · Tutors'),
        findsOneWidget,
      );
      expect(find.text('3 items'), findsNothing);
      expect(find.text('2 tutor moves'), findsNothing);
      final empty = find.byWidgetPredicate(
        (w) => w is AreaTile && w.entry.index == 4,
      );
      expect(empty, findsNothing);
      final league = find.byWidgetPredicate(
        (w) => w is AreaTile && w.entry.index == 2,
      );
      await tester.ensureVisible(league);
      expect(league.hitTestable(), findsOneWidget);
      await tester.tap(league);
      await tester.pumpAndSettle();
      // Inspect the pushed page, rather than the URI published to the platform.
      // Imperative navigation does not necessarily update that URI.
      expect(find.byType(AreaPage), findsOneWidget);
      expect(tester.widget<AreaPage>(find.byType(AreaPage)).areaIndex, 2);
      expect(find.text('Trainer Second'), findsOneWidget);
      expect(find.text('Trainer First'), findsNothing);

      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(AreaDexPage), findsOneWidget);
      final otherLeague = find.byWidgetPredicate(
        (w) => w is AreaTile && w.entry.index == 1,
      );
      await tester.ensureVisible(otherLeague);
      expect(otherLeague.hitTestable(), findsOneWidget);
      await tester.tap(otherLeague);
      await tester.pumpAndSettle();
      expect(find.byType(AreaPage), findsOneWidget);
      expect(tester.widget<AreaPage>(find.byType(AreaPage)).areaIndex, 1);
      expect(find.text('Trainer First'), findsOneWidget);
      expect(find.text('Trainer Second'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('capture tile opens Pokemon info and back restores the area', (
    tester,
  ) async {
    final router = await mount(tester, AreaPage(data: data, areaIndex: 0));
    expect(find.text('Lv. 2 - 4'), findsWidgets);
    expect(find.text('40%'), findsOneWidget);
    await tester.tap(find.byType(AreaPokemonTile).first);
    await tester.pumpAndSettle();
    expect(find.text('Pokemon detail 1'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(AreaPage), findsOneWidget);
    expect(find.text('Route Test'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('existing item and move tiles open their shared modals', (
    tester,
  ) async {
    await mount(tester, AreaPage(data: data, areaIndex: 0));
    await tester.tap(find.text('Items'));
    await tester.pumpAndSettle();
    expect(find.text('On ground'), findsOneWidget);
    final ball = find.widgetWithText(ItemTile, 'Ball');
    expect(ball, findsOneWidget);
    expect(
      find.descendant(of: ball, matching: find.text('×2')),
      findsOneWidget,
    );
    expect(find.text('ROM item description.'), findsNothing);
    expect(
      tester.widget<ItemTile>(find.byType(ItemTile).first).compact,
      isTrue,
    );
    await tester.tap(find.byType(ItemTile).first);
    await tester.pumpAndSettle();
    expect(find.byType(CustomModal), findsOneWidget);
    expect(find.text('IN-GAME TEXT'), findsOneWidget);
    expect(find.text('ROM item description.'), findsOneWidget);
    Navigator.of(tester.element(find.byType(CustomModal))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tutors'));
    await tester.pumpAndSettle();
    expect(find.byType(MoveTableHeader), findsOneWidget);
    await tester.tap(find.byType(MoveTile).first);
    await tester.pumpAndSettle();
    expect(tester.widget<MoveModal>(find.byType(MoveModal)).move.id, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'one item heading contains later paliers without losing their tiles',
    (tester) async {
      final payload = areaPayload();
      (payload['items'] as Map)['4'] = itemRow(
        4,
        'Future Item',
        description: 'Future description.',
      );
      addRecord(payload, 'acquisitions', {
        'kind': 'item',
        'method': 'ground',
        'areaIds': ['route-test'],
        'itemId': 4,
        'quantity': 1,
        'availability': availableFrom(payload, 1),
      });
      data = catalogOf(payload);
      await mount(tester, AreaPage(data: data, areaIndex: 0));
      await tester.tap(find.text('Items'));
      await tester.pumpAndSettle();
      expect(find.text('On ground'), findsOneWidget);
      final future = find.byWidgetPredicate(
        (w) => w is ItemTile && w.item.id == 4,
      );
      // The milestone of the later item is its heading. Shops reuse it.
      final heading = find.text('After First Cap').first;
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(heading, 100, scrollable: scrollable);
      await Scrollable.ensureVisible(tester.element(heading), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(heading, findsOneWidget);
      expect(find.text('On ground'), findsOneWidget);
      expect(future, findsOneWidget);
      final position = tester.state<ScrollableState>(scrollable).position;
      final headingOffset = tester.getTopLeft(heading).dy + position.pixels;
      await tester.scrollUntilVisible(future, 100, scrollable: scrollable);
      await Scrollable.ensureVisible(tester.element(future), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(
        headingOffset,
        lessThan(tester.getTopLeft(future).dy + position.pixels),
      );
      expect(
        find.descendant(of: future, matching: find.text('Future Item')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: future, matching: find.text('×1')),
        findsOneWidget,
      );
      expect(
        tester.widget<ItemTile>(future).tintColor,
        CustomThemeData.progressionColor,
      );
      expect(find.text('Future description.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('an item location opens its area page', (tester) async {
    await mount(
      tester,
      Scaffold(
        body: ItemTile(item: data.items[1]!, data: data),
      ),
    );
    await tester.tap(find.byType(ItemTile));
    await tester.pumpAndSettle();
    final draggable = tester.widget<DraggableScrollableSheet>(
      find.byType(DraggableScrollableSheet),
    );
    draggable.controller!.jumpTo(draggable.maxChildSize);
    await tester.pumpAndSettle();
    final location = find.text('Route Test').first;
    await tester.scrollUntilVisible(
      location,
      160,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(location), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(location);
    await tester.pumpAndSettle();
    expect(find.byType(AreaPage), findsOneWidget);
    expect(tester.widget<AreaPage>(find.byType(AreaPage)).areaIndex, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Pokemon location opens its area page', (tester) async {
    await mount(
      tester,
      Scaffold(
        body: PokemonInfoPage(
          data: data,
          species: data.species[1]!,
          colors: const [
            Colors.black,
            Colors.green,
            Colors.lightGreen,
            Colors.white,
            Colors.white,
          ],
        ),
      ),
    );
    final location = find.text('Route Test').first;
    await tester.scrollUntilVisible(
      location,
      200,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 100,
    );
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(location), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(location);
    await tester.pumpAndSettle();
    expect(find.byType(AreaPage), findsOneWidget);
    expect(tester.widget<AreaPage>(find.byType(AreaPage)).areaIndex, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'section buttons and Tutor columns remain visible during scrolling',
    (tester) async {
      final payload = areaPayload();
      for (var id = 20; id < 40; id++) {
        (payload['moves'] as Map)['$id'] = moveRow(id, 'Tutor Move $id');
        addRecord(payload, 'acquisitions', {
          'kind': 'move',
          'method': 'tutor',
          'areaIds': ['route-test'],
          'moveId': id,
          'availability': availableFrom(payload, 0),
        });
      }
      data = catalogOf(payload);
      await mount(tester, AreaPage(data: data, areaIndex: 0));
      await tester.tap(find.text('Tutors'));
      await tester.pumpAndSettle();
      final buttons = find.byKey(const ValueKey('area-section-buttons'));
      final header = find.byType(MoveTableHeader);
      final buttonTop = tester.getTopLeft(buttons).dy;
      final headerTop = tester.getTopLeft(header).dy;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0),
      );
      expect(tester.getTopLeft(buttons).dy, closeTo(buttonTop, 1));
      expect(tester.getTopLeft(header).dy, closeTo(headerTop, 1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'empty sections are hidden and absent data has no invented stats',
    (tester) async {
      await mount(tester, AreaPage(data: data, areaIndex: 3));
      expect(find.text('Tutors'), findsOneWidget);
      expect(find.text('Pokémon'), findsNothing);
      expect(find.text('Items'), findsNothing);
      expect(find.text('Trainers'), findsNothing);
      await mount(tester, AreaPage(data: data, areaIndex: 4));
      expect(find.byKey(const ValueKey('area-section-buttons')), findsNothing);
      expect(find.text('No information provided.'), findsOneWidget);
      await mount(tester, AreaPage(data: data, areaIndex: 5));
      expect(find.byType(AreaPokemonTile), findsOneWidget);
      final tile = find.byType(AreaPokemonTile);
      expect(
        find.descendant(of: tile, matching: find.textContaining('Lv.')),
        findsNothing,
      );
      expect(
        find.descendant(of: tile, matching: find.textContaining('%')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 360.0, 400.0, 600.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('area sections fit width $width and text scale $scale', (
        tester,
      ) async {
        await mount(
          tester,
          AreaPage(data: data, areaIndex: 0),
          width: width,
          scale: scale,
        );
        for (final section in ['Items', 'Trainers', 'Tutors', 'Pokémon']) {
          await tester.tap(find.text(section));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        await mount(
          tester,
          Scaffold(body: AreaDexPage(data: data)),
          width: width,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final theme in [ThemeData.light(), ThemeData.dark()]) {
    testWidgets('level bar uses the active ${theme.brightness.name} theme', (
      tester,
    ) async {
      await mount(tester, AreaPage(data: data, areaIndex: 0), theme: theme);
      final level = find.descendant(
        of: find.byType(AreaPokemonTile).first,
        matching: find.text('Lv. 2 - 4'),
      );
      expect(
        tester.widget<Text>(level).style!.color,
        theme.brightness == Brightness.dark
            ? CustomThemeData.darkWhiteColor
            : CustomThemeData.greyColor,
      );
      expect(tester.takeException(), isNull);
    });
  }

  test(
    'encounter color boundaries include 50, 15 and 5 in the requested bands',
    () {
      for (final rate in [100, 51]) {
        expect(encounterRateColor(rate), CustomThemeData.encounterGreen);
      }
      for (final rate in [50, 16]) {
        expect(encounterRateColor(rate), CustomThemeData.encounterLightGreen);
      }
      expect(encounterRateColor(15), CustomThemeData.encounterYellow);
      expect(
        encounterRateColor(10),
        Color.lerp(
          CustomThemeData.encounterOrange,
          CustomThemeData.encounterYellow,
          0.5,
        ),
      );
      for (final rate in [5, 1, 0]) {
        expect(encounterRateColor(rate), CustomThemeData.encounterRateRed);
      }
    },
  );
}
