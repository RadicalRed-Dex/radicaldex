import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/screens/area_page.dart';
import 'package:radicaldex/screens/categories/areadex.dart';
import 'package:radicaldex/widgets/area_pokemon_tile.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/gender_ratio_bar.dart';
import 'package:radicaldex/widgets/item_tile.dart';

import 'support/area_navigation_fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

import 'support/catalog_builder.dart';

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_navigation_');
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
  Future<void> mount(
    WidgetTester tester,
    Widget child, {
    double scale = 1,
  }) async {
    await tester.binding.setSurfaceSize(const Size(320, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: child,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('group list shows the total and the labels of visible floors', (
    tester,
  ) async {
    final data = areaNavigationFixture();
    await mount(tester, Scaffold(body: AreaDexPage(data: data)));
    final moon = find.byWidgetPredicate(
      (w) => w is AreaTile && w.entry.id == 'mt-moon',
    );
    expect(moon, findsOneWidget);
    expect(
      find.descendant(of: moon, matching: find.text('Mt. Moon')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: moon, matching: find.text('3 Pokémon · 1F / B1F')),
      findsOneWidget,
    );
    expect(find.text('Pewter City Poke Center'), findsNothing);
    expect(find.text('Mt. Moon B1F'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'first visible floor opens by default and selecting B1F changes content',
    (tester) async {
      final data = areaNavigationFixture();
      final index = data.areas.indexWhere((a) => a.id == '1-1');
      await mount(tester, AreaPage(data: data, areaIndex: index));
      expect(find.text('Mt. Moon'), findsOneWidget);
      expect(find.byType(AreaPokemonTile), findsOneWidget);
      expect(
        find.text('B2F'),
        findsNothing,
        reason: 'Care-only and empty sub-zones stay hidden.',
      );
      final selector = find.byKey(const ValueKey('area-subzone-selector'));
      final sections = find.byKey(const ValueKey('area-section-buttons'));
      expect(
        tester.getTopLeft(selector).dy,
        lessThan(tester.getTopLeft(sections).dy),
      );
      await tester.tap(
        find.byKey(const ValueKey<(String, String)>(('area-subzone', '1-2'))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AreaPokemonTile), findsNWidgets(2));
      await tester.tap(find.text('Items'));
      await tester.pumpAndSettle();
      expect(find.byType(ItemTile), findsOneWidget);
      expect(
        tester.widget<ItemTile>(find.byType(ItemTile)).quantityText,
        '×1 / ×4',
      );
      expect(
        tester.widget<ItemTile>(find.byType(ItemTile)).trailingQuantity,
        isTrue,
      );
      expect(find.text('×1 / ×4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('an existing child-map link opens the correct floor', (
    tester,
  ) async {
    final data = areaNavigationFixture();
    await mount(
      tester,
      AreaPage(
        data: data,
        areaIndex: data.areas.indexWhere((a) => a.id == '1-2'),
      ),
    );
    expect(find.byType(AreaPokemonTile), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Areas and section controls stay fixed during vertical content scrolling',
    (tester) async {
      final p = areaNavigationPayload();
      for (var i = 0; i < 35; i++) {
        p['acquisitions'].add({
          'id': 'scroll:item:$i',
          'kind': 'item',
          'method': 'gift',
          'areaIds': ['1-47'],
          'itemId': 1,
          'availability': [
            {'requirements': <dynamic>[], 'quantity': 1},
          ],
        });
      }
      final data = catalogOf(p);
      await mount(
        tester,
        AreaPage(
          data: data,
          areaIndex: data.areas.indexWhere((a) => a.id == '1-47'),
        ),
      );
      await tester.tap(find.text('Items'));
      await tester.pumpAndSettle();
      final selector = find.byKey(const ValueKey('area-subzone-selector'));
      final sections = find.byKey(const ValueKey('area-section-buttons'));
      final selectorTop = tester.getTopLeft(selector);
      final sectionsTop = tester.getTopLeft(sections);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      final scroll = find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scroll).position.pixels,
        greaterThan(0),
      );
      expect(tester.getTopLeft(selector), selectorTop);
      expect(tester.getTopLeft(sections), sectionsTop);
      expect(find.text('Areas').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('chapter caps follow ROM data and update when Hardcore changes', (
    tester,
  ) async {
    final p = areaNavigationPayload();
    final stage = (p['progression']['stages'] as List).singleWhere(
      (s) => s['id'] == 0,
    );
    stage['levels']['normal'] = 19;
    stage['levels']['hardcore'] = 21;
    final data = catalogOf(p);
    await mount(
      tester,
      Scaffold(
        body: AreaDexPage(data: data, search: 'Viridian City Poke Center'),
      ),
    );
    expect(find.text('Pre-Brock'), findsOneWidget);
    expect(find.text('Level cap: Lv. 19'), findsOneWidget);
    await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
    await tester.pumpAndSettle();
    expect(find.text('Level cap: Lv. 21'), findsOneWidget);
    expect(find.text('Level cap: Lv. 19'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'floor buttons stay on one horizontally scrollable line with enlarged text',
    (tester) async {
      final data = areaNavigationFixture();
      await mount(
        tester,
        AreaPage(
          data: data,
          areaIndex: data.areas.indexWhere((a) => a.id == '1-47'),
        ),
        scale: 2,
      );
      final selector = find.byKey(const ValueKey('area-subzone-selector'));
      expect(
        find.descendant(of: selector, matching: find.byType(Scrollbar)),
        findsNothing,
      );
      final scroll = find.descendant(
        of: selector,
        matching: find.byType(Scrollable),
      );
      expect(scroll, findsOneWidget);
      expect(
        tester.widget<Scrollable>(scroll).axisDirection,
        AxisDirection.right,
      );
      expect(
        tester.state<ScrollableState>(scroll).position.maxScrollExtent,
        greaterThan(0),
      );
      final last = find.byKey(
        const ValueKey<(String, String)>(('area-subzone', '1-57')),
      );
      final first = find.byKey(
        const ValueKey<(String, String)>(('area-subzone', '1-47')),
      );
      expect(
        tester.getTopLeft(first).dy,
        closeTo(tester.getTopLeft(last).dy, 0.1),
      );
      expect(find.text('Areas'), findsOneWidget);
      expect(find.byIcon(Icons.location_on_outlined), findsOneWidget);
      await tester.scrollUntilVisible(last, 100, scrollable: scroll);
      await tester.tap(last);
      await tester.pumpAndSettle();
      expect(find.text('Silph Co.'), findsOneWidget);
      expect(find.byType(AreaPokemonTile), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'Bulbasaur ratios retain their values without overflow at scale $scale',
      (tester) async {
        await mount(
          tester,
          const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: GenderRatioBar(
                femalePercent: 12.5,
                textColor: Colors.black,
              ),
            ),
          ),
          scale: scale,
        );
        expect(find.text('87.5%'), findsOneWidget);
        expect(find.text('12.5%'), findsOneWidget);
        expect(
          tester.getSize(find.byKey(const ValueKey('gender-female-bar'))).width,
          greaterThan(288 * 0.125),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final female in <double?>[0, 100, null]) {
    testWidgets('single-gender and genderless ratios render: $female', (
      tester,
    ) async {
      await mount(
        tester,
        Scaffold(
          body: GenderRatioBar(femalePercent: female, textColor: Colors.black),
        ),
        scale: 2,
      );
      expect(
        find.text(female == null ? 'Unknown gender' : '100%'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
