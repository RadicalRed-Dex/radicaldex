import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/screens/area_page.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/area_pokemon_tile.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/area_trainer_tile.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/move_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/area_progression_fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

void main() {
  late Directory directory;
  late DexData data;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp(
      'radicaldex_progression_',
    );
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
    CatalogStore().useMemoryCatalog();
  });
  setUp(() async {
    data = areaProgressionFixture();
    await Hive.box<bool>(CaughtPokemon.boxName).clear();
    await Hive.box<bool>(CaughtPokemon.shinyBoxName).clear();
    await Hive.box<String>(Settings.boxName).clear();
    await CatalogStore().setDexData(data);
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester, {
    int index = 6,
    double width = 400,
    double scale = 1,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: CustomThemeData.data,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: AreaPage(data: data, areaIndex: index),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> selectCap(WidgetTester tester, int cap) async {
    await tester.runAsync(() => Settings.setLevelCap(cap));
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder target) async {
    final scrollable = find.byType(Scrollable).first;
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(target, 150, scrollable: scrollable);
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
    await tester.pumpAndSettle();
  }

  /// Checks the colour of every "After ..." heading with [text]. Stage-gated
  /// acquisitions carry their milestone, so their heading is a condition.
  void headingColor(WidgetTester tester, String text, Color expected) {
    final captions = find.text(text);
    expect(captions, findsWidgets);
    for (final caption in captions.evaluate()) {
      expect((caption.widget as Text).style!.color, expected);
      final heading = find
          .ancestor(
            of: find.byWidget(caption.widget),
            matching: find.byType(Column),
          )
          .first;
      final line = find.descendant(
        of: heading,
        matching: find.byType(ColoredBox),
      );
      expect(tester.widget<ColoredBox>(line).color, expected);
    }
  }

  void markerColor(WidgetTester tester, Object key, Color expected) {
    // _capMarker receives Object, so its keys are ValueKey<Object>.
    // A ValueKey inferred from a record has a different runtime type.
    final marker = find.byKey(ValueKey<Object>(key));
    expect(marker, findsOneWidget);
    final caption = find.descendant(of: marker, matching: find.byType(Text));
    expect(tester.widget<Text>(caption).style!.color, expected);
    final line = find.descendant(of: marker, matching: find.byType(ColoredBox));
    expect(tester.widget<ColoredBox>(line).color, expected);
  }

  Finder trainerTile(int id) => find.byWidgetPredicate(
    (widget) =>
        widget is AreaTrainerTile &&
        widget.battle.sequence.any(
          (round) => round.trainers.any(
            (trainer) => !trainer.isPartner && trainer.id == id,
          ),
        ),
  );

  Container trainerCard(WidgetTester tester, Finder tile) =>
      tester.widget<Container>(
        find.descendant(of: tile, matching: find.byType(Container)).first,
      );

  test(
    'care packages remain in the data but do not create an Items section',
    () {
      final catalog = AreaCatalog.fromData(data);
      final entry = catalog.entries[7];
      expect(
        data.source.acquisitionsAt(entry.area.id).single.method,
        'carePackage',
      );
      expect(entry.items, isEmpty);
      expect(entry.sections, isEmpty);
      expect(
        catalog.entries[6].items.every((g) => g.label != 'Care packages'),
        isTrue,
      );
    },
  );

  testWidgets(
    'all item paliers stay visible and passed paliers become white and untinted',
    (tester) async {
      await mount(tester);
      await tester.tap(find.text('Items'));
      await tester.pumpAndSettle();
      final second = find.byWidgetPredicate(
        (w) => w is ItemTile && w.item.id == 2,
      );
      final third = find.byWidgetPredicate(
        (w) => w is ItemTile && w.item.id == 3,
      );
      expect(find.text('On ground'), findsOneWidget);
      expect(find.text('Care packages'), findsNothing);
      expect(find.text('1x Care-only item'), findsNothing);
      headingColor(
        tester,
        'After First Cap',
        CustomThemeData.progressionTextColor,
      );
      headingColor(
        tester,
        'After Second Cap',
        CustomThemeData.progressionTextColor,
      );
      expect(
        tester.widget<ItemTile>(second).tintColor,
        CustomThemeData.progressionColor,
      );
      await selectCap(tester, 1);
      headingColor(tester, 'After First Cap', CustomThemeData.whiteColor);
      headingColor(
        tester,
        'After Second Cap',
        CustomThemeData.progressionTextColor,
      );
      expect(tester.widget<ItemTile>(second).tintColor, isNull);
      expect(
        tester.widget<ItemTile>(third).tintColor,
        CustomThemeData.progressionColor,
      );
      await selectCap(tester, 2);
      headingColor(tester, 'After First Cap', CustomThemeData.whiteColor);
      headingColor(tester, 'After Second Cap', CustomThemeData.whiteColor);
      expect(tester.widget<ItemTile>(third).tintColor, isNull);
      expect(find.byType(ItemTile), findsNWidgets(3));
      await selectCap(tester, 0);
      headingColor(
        tester,
        'After First Cap',
        CustomThemeData.progressionTextColor,
      );
      expect(
        tester.widget<ItemTile>(second).tintColor,
        CustomThemeData.progressionColor,
      );
    },
  );

  testWidgets(
    'wild encounters ignore caps while gift and raid markers track progression',
    (tester) async {
      await mount(tester);
      final pokemon = find.byWidgetPredicate(
        (w) => w is AreaPokemonTile && w.encounter.minLevel == 5,
      );
      Color background() =>
          (tester
                      .widget<Container>(
                        find
                            .descendant(
                              of: pokemon,
                              matching: find.byType(Container),
                            )
                            .first,
                      )
                      .decoration!
                  as BoxDecoration)
              .color!;
      final before = background();
      expect(find.text('Walking (Day)'), findsOneWidget);
      await reveal(tester, find.text('Gift'));
      expect(find.text('Gift'), findsOneWidget);
      for (final cap in [0, 1, 2]) {
        expect(
          find.byKey(
            ValueKey<Object>(('area-pokemon-cap', 'Walking (Day)', cap)),
          ),
          findsNothing,
        );
      }
      for (final color in [
        CustomThemeData.progressionTextColor,
        CustomThemeData.whiteColor,
      ]) {
        if (color == CustomThemeData.whiteColor) await selectCap(tester, 2);
        for (final cap in [1, 2]) {
          final key = ('area-pokemon-cap', 'Raid Dens (1-star)', cap);
          await reveal(tester, find.byKey(ValueKey<Object>(key)));
          markerColor(tester, key, color);
        }
        for (final heading in ['After First Cap', 'After Second Cap']) {
          await reveal(tester, find.text(heading).first);
          headingColor(tester, heading, color);
        }
      }
      await reveal(tester, pokemon);
      expect(background(), before);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'tutor and trainer future tiles lose their tint when the cap is reached',
    (tester) async {
      await mount(tester);
      await tester.tap(find.text('Tutors'));
      await tester.pumpAndSettle();
      final secondMove = find.byWidgetPredicate(
        (w) => w is MoveTile && w.move.id == 1,
      );
      final thirdMove = find.byWidgetPredicate(
        (w) => w is MoveTile && w.move.id == 3,
      );
      headingColor(
        tester,
        'After First Cap',
        CustomThemeData.progressionTextColor,
      );
      headingColor(
        tester,
        'After Second Cap',
        CustomThemeData.progressionTextColor,
      );
      expect(
        tester.widget<MoveTile>(secondMove).tintColor,
        CustomThemeData.progressionColor,
      );
      await selectCap(tester, 1);
      headingColor(tester, 'After First Cap', CustomThemeData.whiteColor);
      expect(tester.widget<MoveTile>(secondMove).tintColor, isNull);
      expect(
        tester.widget<MoveTile>(thirdMove).tintColor,
        CustomThemeData.progressionColor,
      );

      await tester.tap(find.text('Trainers'));
      await tester.pumpAndSettle();
      final thirdTrainer = trainerTile(3);
      final secondTrainer = trainerTile(2);
      final normal = areaCardColor(tester.element(secondTrainer));
      Color tileColor(Finder finder) =>
          (trainerCard(tester, finder).decoration! as BoxDecoration).color!;
      headingColor(tester, 'After First Cap', CustomThemeData.whiteColor);
      headingColor(
        tester,
        'After Second Cap',
        CustomThemeData.progressionTextColor,
      );
      expect(tileColor(secondTrainer), normal);
      expect(tileColor(thirdTrainer), isNot(normal));
      await selectCap(tester, 2);
      headingColor(tester, 'After Second Cap', CustomThemeData.whiteColor);
      expect(tileColor(thirdTrainer), normal);
      expect(find.text('Trainer First'), findsOneWidget);
      expect(find.text('Trainer Second'), findsOneWidget);
      expect(find.text('Trainer Third'), findsOneWidget);
      await tester.tap(find.text('Tutors'));
      await tester.pumpAndSettle();
      headingColor(tester, 'After Second Cap', CustomThemeData.whiteColor);
      expect(tester.widget<MoveTile>(thirdMove).tintColor, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a care-only area has no empty Items button', (tester) async {
    await mount(tester, index: 7);
    expect(find.text('Items'), findsNothing);
    expect(find.text('Care packages'), findsNothing);
    expect(find.text('No information provided.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a single phase for the entire area has no markers or future tints',
    (tester) async {
      await mount(tester, index: 8);
      final entry = AreaCatalog.fromData(data).entries[8];
      expect(entry.hasProgression, isFalse);
      expect(AreaCatalog.fromData(data).entries[6].hasProgression, isTrue);
      expect(find.byType(AreaPokemonTile), findsNWidgets(2));
      for (final section in ['Pokémon', 'Items', 'Tutors', 'Trainers']) {
        await tester.tap(find.text(section));
        await tester.pumpAndSettle();
        expect(find.text('Progression requirement'), findsNothing);
      }
      final trainer = trainerTile(2);
      expect(tester.widget<AreaTrainerTile>(trainer).locked, isFalse);
      final decoration =
          trainerCard(tester, trainer).decoration! as BoxDecoration;
      expect(decoration.color, areaCardColor(tester.element(trainer)));
      expect(decoration.border, isNull);
      await tester.tap(find.text('Items'));
      await tester.pumpAndSettle();
      expect(tester.widget<ItemTile>(find.byType(ItemTile)).tintColor, isNull);
      await tester.tap(find.text('Tutors'));
      await tester.pumpAndSettle();
      expect(tester.widget<MoveTile>(find.byType(MoveTile)).tintColor, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('progression compares the entire area rather than one section', (
    tester,
  ) async {
    await mount(tester, index: 9);
    expect(AreaCatalog.fromData(data).entries[9].hasProgression, isTrue);
    await tester.tap(find.text('Tutors'));
    await tester.pumpAndSettle();
    headingColor(
      tester,
      'After First Cap',
      CustomThemeData.progressionTextColor,
    );
    expect(
      tester.widget<MoveTile>(find.byType(MoveTile)).tintColor,
      CustomThemeData.progressionColor,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the first positive cap is the area baseline', (tester) async {
    await mount(tester, index: 10);
    final entry = AreaCatalog.fromData(data).entries[10];
    expect(entry.firstCap, 3);
    headingColor(
      tester,
      'After Fourth Cap',
      CustomThemeData.progressionTextColor,
    );
    await tester.tap(find.text('Items'));
    await tester.pumpAndSettle();
    headingColor(
      tester,
      'After Fourth Cap',
      CustomThemeData.progressionTextColor,
    );
    final first = find.byWidgetPredicate(
      (w) => w is ItemTile && w.item.id == 1,
    );
    expect(tester.widget<ItemTile>(first).tintColor, isNull);
    await tester.tap(find.text('Trainers'));
    await tester.pumpAndSettle();
    headingColor(
      tester,
      'After Fourth Cap',
      CustomThemeData.progressionTextColor,
    );
    expect(tester.widget<AreaTrainerTile>(trainerTile(1)).locked, isFalse);
    expect(tester.widget<AreaTrainerTile>(trainerTile(2)).locked, isTrue);
    await selectCap(tester, 6);
    expect(tester.widget<AreaTrainerTile>(trainerTile(2)).locked, isFalse);
    await selectCap(tester, 0);
    await tester.tap(find.text('Tutors'));
    await tester.pumpAndSettle();
    headingColor(
      tester,
      'After Fourth Cap',
      CustomThemeData.progressionTextColor,
    );
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 600.0]) {
    testWidgets('progression markers fit width $width with enlarged text', (
      tester,
    ) async {
      await mount(tester, width: width, scale: 2);
      for (final section in ['Items', 'Tutors', 'Trainers', 'Pokémon']) {
        await tester.tap(find.text(section));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }
}
