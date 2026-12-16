import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/screens/categories/movedex.dart';
import 'package:radicaldex/screens/pokemon/pokemon_moves_page.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/move_catalog.dart';
import 'package:radicaldex/widgets/measure_size.dart';
import 'package:radicaldex/widgets/move_modal.dart';
import 'package:radicaldex/widgets/move_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/catalog_builder.dart';
import 'support/move_fixture.dart';
import 'support/npc_fixture.dart';
import 'support/acquisitions_moves_fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

void main() {
  late Directory directory;
  late DexData data;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_moves_');
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
    CatalogStore().useMemoryCatalog();
  });
  setUp(() async {
    data = moveFixture();
    await Hive.box<bool>(CaughtPokemon.boxName).clear();
    await Hive.box<bool>(CaughtPokemon.shinyBoxName).clear();
    await Hive.box<String>(Settings.boxName).clear();
    await CatalogStore().setDexData(data);
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> pumpBody(
    WidgetTester tester,
    Widget child, {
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
        home: Scaffold(body: child),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMove(WidgetTester tester, {int id = 1}) async {
    await pumpBody(tester, MoveTile(data: data, move: data.moves[id]!));
    await tester.tap(find.byType(MoveTile));
    await tester.pumpAndSettle();
  }

  DraggableScrollableSheet sheet(WidgetTester tester) => tester
      .widget<DraggableScrollableSheet>(find.byType(DraggableScrollableSheet));
  ScrollController body(WidgetTester tester) => tester
      .widget<CustomScrollView>(find.byType(CustomScrollView))
      .controller!;

  testWidgets('dex values align with the 52/16/16/16 column banner', (
    tester,
  ) async {
    await pumpBody(tester, const MoveDexPage());
    final header = find.byType(MoveTableHeader);
    final firstTile = find.byType(MoveTile).first;
    final power = find.descendant(of: header, matching: find.text('Power'));
    final value = find.descendant(of: firstTile, matching: find.text('40'));
    expect(
      tester.getCenter(value).dx,
      closeTo(tester.getCenter(power).dx, 0.01),
    );
    // 400 wide, minus the shared outer margins (16) and inner padding (24).
    expect(tester.getCenter(power).dx, closeTo(20 + 360 * 0.60, 0.01));
    final accuracy = find.descendant(of: header, matching: find.text('Acc.'));
    expect(tester.getCenter(accuracy).dx, closeTo(20 + 360 * 0.76, 0.01));
  });

  testWidgets('dex combines name, type and category filters', (tester) async {
    await pumpBody(
      tester,
      const MoveDexPage(search: 'flame', type: 10, category: 1),
    );
    expect(find.byType(MoveTile), findsOneWidget);
    expect(find.text('Flame Move'), findsOneWidget);
    expect(find.text('Flame Shield'), findsNothing);
  });

  for (final width in [320.0, 600.0]) {
    testWidgets(
      'NPC portrait aligns with its zone at width $width and enlarged text',
      (tester) async {
        final payload = movePayload();
        payload['assets']['npcs'] = {'tutor-house:1': testNpcSprite};
        for (final row in (payload['acquisitions'] as List).take(2)) {
          row['npcSpriteId'] = 'tutor-house:1';
        }
        data = catalogOf(payload);
        await CatalogStore().setDexData(data);
        await pumpBody(
          tester,
          MoveTile(data: data, move: data.moves[1]!),
          width: width,
          scale: 2,
        );
        await tester.tap(find.byType(MoveTile));
        await tester.pumpAndSettle();
        sheet(tester).controller!.jumpTo(sheet(tester).maxChildSize);
        await tester.pumpAndSettle();
        final modalScrollable = find.descendant(
          of: find.byType(MoveModal),
          matching: find.byType(Scrollable),
        );
        final tutorTab = find.text('Tutor');
        // At narrow widths and enlarged text, the description can leave the
        // method selector outside the visible slivers even in an expanded sheet.
        await tester.scrollUntilVisible(
          tutorTab,
          120,
          scrollable: modalScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(tutorTab);
        await tester.pumpAndSettle();
        final image = find.byType(Image);
        await tester.scrollUntilVisible(
          image,
          100,
          scrollable: modalScrollable,
        );
        await Scrollable.ensureVisible(tester.element(image), alignment: 0.7);
        await tester.pumpAndSettle();
        final zone = find.text('Tutor House');
        expect(image, findsOneWidget);
        expect(zone, findsOneWidget);
        expect(
          tester.getCenter(image).dx,
          greaterThan(tester.getCenter(zone).dx),
        );
        expect(
          tester.getCenter(image).dy,
          closeTo(tester.getCenter(zone).dy, 0.01),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Struggle renders a dash with Normal color and Physical category',
    (tester) async {
      await pumpBody(tester, MoveTile(data: data, move: data.moves[165]!));
      expect(find.text('-'), findsOneWidget);
      expect(find.text('PHYSICAL'), findsOneWidget);
      expect(
        tester
            .widgetList<Container>(find.byType(Container))
            .any((container) => container.color == data.types[0]!.colors),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Pokemon TM and Tutor tabs skip sentinel zero and missing slots',
    (tester) async {
      await pumpBody(
        tester,
        PokemonMovesPage(
          data: data,
          species: data.species[1]!,
          titleMaxLines: 1,
          colors: const [
            Colors.black,
            Colors.green,
            Colors.lightGreen,
            Colors.white,
            Colors.white,
          ],
        ),
      );
      await tester.tap(find.text('TM'));
      await tester.pumpAndSettle();
      expect(find.byType(MoveTile), findsOneWidget);
      expect(tester.widget<MoveTile>(find.byType(MoveTile)).move.id, 1);
      await tester.tap(find.text('Tutor'));
      await tester.pumpAndSettle();
      expect(find.byType(MoveTile), findsOneWidget);
      await tester.tap(find.byType(MoveTile));
      await tester.pumpAndSettle();
      expect(tester.widget<MoveModal>(find.byType(MoveModal)).move.id, 1);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 360.0, 400.0, 600.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'move rows fit $width wide, text $scale, and a short Pokemon viewport',
        (tester) async {
          data.moves[1] = testMove(
            1,
            'A Very Long Regional Multi Word Attack Name',
          );
          await pumpBody(
            tester,
            const MoveDexPage(),
            width: width,
            scale: scale,
          );
          expect(tester.takeException(), isNull);
          await pumpBody(
            tester,
            Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: 200,
                child: PokemonMovesPage(
                  data: data,
                  species: data.species[1]!,
                  titleMaxLines: 3,
                  colors: const [
                    Colors.black,
                    Colors.green,
                    Colors.lightGreen,
                    Colors.white,
                    Colors.white,
                  ],
                ),
              ),
            ),
            width: width,
            scale: scale,
          );
          expect(tester.takeException(), isNull);
          await tester.binding.setSurfaceSize(
            Size(width == 320 ? 600 : 320, 600),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'move modal shows secondary stats, description and ordinary methods',
    (tester) async {
      await openMove(tester);
      expect(find.byType(MoveModal), findsOneWidget);
      for (final label in ['Level', 'TM', 'Egg', 'Tutor', 'IN-GAME TEXT']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Priority'), findsOneWidget);
      expect(find.text('Effect'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('Cooldown'), findsNothing);
    },
  );

  testWidgets('gift-only move opens directly on Don without ordinary tabs', (
    tester,
  ) async {
    data = acquisitionsMovesFixture();
    // Exercise the Don-only fallback with no ordinary compatibility in this fixture.
    for (final species in data.species.values) {
      species.levelupMoves.clear();
      species.tmMoves.clear();
      species.eggMoves.clear();
      species.tutorMoves.clear();
    }
    await tester.runAsync(() => CatalogStore().setDexData(data));
    await openMove(tester, id: 554);
    sheet(tester).controller!.jumpTo(1);
    await tester.pumpAndSettle();
    expect(find.text('Gift'), findsOneWidget);
    final selected = tester.widget<Semantics>(
      find
          .ancestor(of: find.text('Gift'), matching: find.byType(Semantics))
          .first,
    );
    expect(selected.properties.selected, isTrue);
    for (final method in MoveCatalog.ordinaryMethods) {
      expect(find.text(method.label), findsNothing);
    }
    expect(find.text('No information provided.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an open move modal refreshes its learners when HC changes', (
    tester,
  ) async {
    data = acquisitionsMovesFixture();
    await tester.runAsync(() => CatalogStore().setDexData(data));
    await openMove(tester, id: 14);
    expect(find.text('No information provided.'), findsNothing);
    await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
    await tester.pumpAndSettle();
    expect(find.text('No information provided.'), findsOneWidget);
    expect(find.byKey(const ValueKey('move-method-buttons')), findsNothing);
    await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, false));
    await tester.pumpAndSettle();
    expect(find.text('No information provided.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'empty methods are hidden and TM opens when Level has no learners',
    (tester) async {
      await openMove(tester, id: 2);
      expect(find.text('Level'), findsNothing);
      expect(find.text('Egg'), findsNothing);
      expect(find.text('TM'), findsOneWidget);
      expect(find.text('Tutor'), findsOneWidget);
      expect(find.text('No information provided.'), findsNothing);
      final tm = tester.widget<Semantics>(
        find
            .ancestor(of: find.text('TM'), matching: find.byType(Semantics))
            .first,
      );
      expect(tm.properties.selected, isTrue);
    },
  );

  for (final method in MoveCatalog.ordinaryMethods) {
    testWidgets('${method.label} alone remains visible and selected', (
      tester,
    ) async {
      for (final pokemon in data.species.values) {
        if (method != MoveLearnMethod.level) pokemon.levelupMoves.clear();
        if (method != MoveLearnMethod.tm) pokemon.tmMoves.clear();
        if (method != MoveLearnMethod.egg) pokemon.eggMoves.clear();
        if (method != MoveLearnMethod.tutor) pokemon.tutorMoves.clear();
      }
      await openMove(tester);
      for (final candidate in MoveLearnMethod.values) {
        expect(
          find.text(candidate.label),
          candidate == method ? findsOneWidget : findsNothing,
        );
      }
      final selected = tester.widget<Semantics>(
        find
            .ancestor(
              of: find.text(method.label),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(selected.properties.selected, isTrue);
      expect(find.text('No information provided.'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('only a move without any learners shows the empty message', (
    tester,
  ) async {
    await openMove(tester, id: 165);
    expect(find.byKey(const ValueKey('move-method-buttons')), findsNothing);
    for (final method in MoveLearnMethod.values) {
      expect(find.text(method.label), findsNothing);
    }
    expect(find.text('No information provided.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('inline method changes never collapse the sheet during a frame', (
    tester,
  ) async {
    await openMove(tester);
    body(tester).jumpTo(body(tester).position.maxScrollExtent);
    await tester.pumpAndSettle();
    for (final label in ['TM', 'Egg', 'Tutor', 'Level']) {
      final button = find.text(label).hitTestable();
      expect(button, findsOneWidget);
      await tester.tap(button);
      for (var frame = 0; frame < 12; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(sheet(tester).controller!.size, greaterThanOrEqualTo(0.49));
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'level colors and the boundary follow Normal/Hardcore cap changes',
    (tester) async {
      await openMove(tester);
      sheet(tester).controller!.jumpTo(1);
      await tester.pumpAndSettle();
      final scrollable = find.descendant(
        of: find.byType(MoveModal),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Lv. 20'),
        160,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('Lv. 20')).style!.color,
        CustomThemeData.progressionTextColor,
      );
      await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('Lv. 20')).style!.color,
        CustomThemeData.whiteColor,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'method buttons pin below the title and stay there for a short replacement tab',
    (tester) async {
      for (var id = 10; id < 60; id++) {
        final species = copySpecies(
          data.species[1]!,
          id: id,
          name: 'Pokemon $id',
        );
        species.levelupMoves
          ..clear()
          ..add(DexSpeciesMoves(moveId: 1, unlockLevel: 10));
        data.species[id] = species;
      }
      await openMove(tester);
      sheet(tester).controller!.jumpTo(1);
      await tester.pumpAndSettle();
      final buttons = find.byKey(const ValueKey('move-method-buttons'));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
      await tester.pumpAndSettle();
      final header = find.descendant(
        of: find.byType(PinnedHeaderSliver).first,
        matching: find.byType(MeasureSize),
      );
      final titleBottom = tester.getBottomLeft(header).dy;
      expect(tester.getTopLeft(buttons).dy, closeTo(titleBottom, 1));
      final offset = body(tester).offset;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(body(tester).offset, greaterThan(offset));
      expect(tester.getTopLeft(buttons).dy, closeTo(titleBottom, 1));
      await tester.tap(find.text('TM'));
      for (var frame = 0; frame < 12; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(sheet(tester).controller!.size, closeTo(1, 0.001));
        expect(tester.getTopLeft(buttons).dy, closeTo(titleBottom, 1));
      }
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(buttons).dy, closeTo(titleBottom, 1));
      expect(sheet(tester).controller!.size, closeTo(1, 0.001));
      expect(body(tester).offset, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Tutor tab displays the ROM location beneath its label', (
    tester,
  ) async {
    await openMove(tester);
    sheet(tester).controller!.jumpTo(1);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tutor'));
    await tester.pumpAndSettle();
    expect(find.text('Tutor House'), findsOneWidget);
    expect(find.text('Move Tutor'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
