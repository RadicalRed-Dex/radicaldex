import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_caps.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/screens/categories/abilitydex.dart';
import 'package:radicaldex/screens/pokemon/pokemon_info_page.dart';
import 'package:radicaldex/services/ability_catalog.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/ability_modal.dart';
import 'package:radicaldex/widgets/ability_tile.dart';
import 'package:radicaldex/widgets/custom_modal.dart';
import 'package:radicaldex/widgets/measure_size.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/ability_fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

void main() {
  late Directory directory;
  late DexData data;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_abilities_');
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
    CatalogStore().useMemoryCatalog();
  });

  setUp(() async {
    data = abilityFixture();
    await Hive.box<bool>(CaughtPokemon.boxName).clear();
    await Hive.box<bool>(CaughtPokemon.shinyBoxName).clear();
    await Hive.box<String>(Settings.boxName).clear();
    await CatalogStore().setDexData(data);
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> openSheet(
    WidgetTester tester,
    int id, {
    int index = 0,
    double width = 400,
    double scale = 1,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final entry = AbilityCatalog.fromData(data).entry(id, index)!;
    await tester.pumpWidget(
      MaterialApp(
        theme: CustomThemeData.data,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: AbilityTile(entry: entry, data: data),
        ),
      ),
    );
    await tester.tap(find.byType(AbilityTile));
    await tester.pumpAndSettle();
  }

  Finder inAbilitySheet(Finder finder) =>
      find.descendant(of: find.byType(AbilityModal), matching: finder);

  Future<void> expandSheet(WidgetTester tester) async {
    final sheet = tester.widget<DraggableScrollableSheet>(
      inAbilitySheet(find.byType(DraggableScrollableSheet)),
    );
    sheet.controller!.jumpTo(sheet.maxChildSize);
    await tester.pumpAndSettle();
  }

  Future<void> revealInSheet(WidgetTester tester, Finder target) async {
    await expandSheet(tester);
    await tester.scrollUntilVisible(
      target,
      160,
      scrollable: inAbilitySheet(find.byType(Scrollable)),
      maxScrolls: 100,
    );
    // Center the actual target below the pinned title before interacting with
    // it. A widget can be built in the cache while still being off screen.
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
    await tester.pumpAndSettle();
    expect(target.hitTestable(), findsOneWidget);
  }

  Future<List<int>> allSpecies(WidgetTester tester) async {
    await expandSheet(tester);
    final scroll = tester
        .widget<CustomScrollView>(inAbilitySheet(find.byType(CustomScrollView)))
        .controller!;
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    final rows = <int, int>{};
    var reachedEnd = false;
    // Read the whole lazy list in viewport-sized steps. The set of currently
    // built PokemonTile widgets is not the complete list of matching Pokemon.
    for (var step = 0; step < 100; step++) {
      for (final element in tester.elementList(
        inAbilitySheet(find.byType(PokemonTile)),
      )) {
        final tile = element.widget as PokemonTile;
        final row = element.findAncestorWidgetOfExactType<IndexedSemantics>();
        expect(row, isNotNull, reason: 'Every list row must expose its index.');
        // Track positions, not species IDs, so an accidental duplicate still
        // fails the exact membership/order assertion instead of being hidden.
        rows[row!.index] = tile.species.id;
      }
      final position = scroll.position;
      final next = math.min(
        position.pixels + math.max(40.0, position.viewportDimension / 2),
        position.maxScrollExtent,
      );
      if ((next - position.pixels).abs() < 0.5) {
        reachedEnd = true;
        break;
      }
      scroll.jumpTo(next);
      await tester.pumpAndSettle();
    }
    expect(
      reachedEnd,
      isTrue,
      reason: 'The complete Pokemon list must be read.',
    );
    // Keep the section buttons accessible for the next Normal/Hidden action.
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    final indices = rows.keys.toList()..sort();
    expect(indices, List.generate(indices.length, (index) => index));
    return [for (final index in indices) rows[index]!];
  }

  testWidgets('search includes the alternate name as its own list row', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const Scaffold(body: AbilityDexPage(search: 'sHeLl')),
      ),
    );
    expect(find.byType(AbilityTile), findsOneWidget);
    expect(tester.widget<AbilityTile>(find.byType(AbilityTile)).entry.key, (
      4,
      1,
    ));
  });

  testWidgets(
    'both sections default to Normal and switch to matching Hidden Pokemon',
    (tester) async {
      await openSheet(tester, 4, index: 1);
      expect(find.text('Normal'), findsOneWidget);
      expect(find.text('Hidden'), findsOneWidget);
      expect(await allSpecies(tester), [100, 2]);
      await tester.tap(find.text('Hidden'));
      await tester.pumpAndSettle();
      expect(await allSpecies(tester), [1]);
      await tester.tap(find.text('Normal'));
      await tester.pumpAndSettle();
      expect(await allSpecies(tester), [100, 2]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Normal only shows one button and its Pokemon', (tester) async {
    await openSheet(tester, 5);
    expect(find.text('Normal'), findsOneWidget);
    expect(find.text('Hidden'), findsNothing);
    expect(await allSpecies(tester), [3]);
  });

  testWidgets('Hidden only shows one button, selected on opening', (
    tester,
  ) async {
    await openSheet(tester, 6);
    expect(find.text('Normal'), findsNothing);
    expect(find.text('Hidden'), findsOneWidget);
    expect(await allSpecies(tester), [3]);
  });

  testWidgets(
    'an unused name retains its description and the existing empty message',
    (tester) async {
      await openSheet(tester, 7);
      expect(
        find.descendant(
          of: find.byType(AbilityModal),
          matching: find.text('Unused test.'),
        ),
        findsOneWidget,
      );
      expect(find.text('No information provided.'), findsOneWidget);
      expect(find.text('Normal'), findsNothing);
      expect(find.text('Hidden'), findsNothing);
      expect(find.byType(PokemonTile), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Pokemon tile pushes its info route and back returns to the ability sheet',
    (tester) async {
      final entry = AbilityCatalog.fromData(data).entry(4, 1)!;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(
              body: AbilityTile(entry: entry, data: data),
            ),
          ),
          GoRoute(
            path: '/pokemons/:id',
            builder: (_, state) =>
                Scaffold(body: Text('Pokemon ${state.pathParameters['id']}')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: CustomThemeData.data, routerConfig: router),
      );
      await tester.tap(find.byType(AbilityTile));
      await tester.pumpAndSettle();
      final pokemonName = inAbilitySheet(find.text('Early Shell'));
      await revealInSheet(tester, pokemonName);
      await tester.tap(pokemonName);
      await tester.pumpAndSettle();
      expect(find.text('Pokemon 100'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(AbilityModal), findsOneWidget);
      expect(find.text('POKÉMON WITH IT'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 360.0, 400.0, 600.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('long names fit at width $width, text scale $scale', (
        tester,
      ) async {
        data = abilityFixture(
          species: [
            abilitySpecies(
              1009,
              1009,
              'Very Long Pokemon Name With A Regional And Mega Form',
              [
                [0, 0],
                [4, 1],
                [0, 0],
              ],
            ),
          ],
        );
        data.abilities[4]!.names[1] = 'A Very Long Alternate Ability Name';
        await openSheet(tester, 4, index: 1, width: width, scale: scale);
        final pokemon = inAbilitySheet(find.byType(PokemonTile));
        await revealInSheet(tester, pokemon);
        expect(find.byType(PokemonTile), findsOneWidget);
        expect(tester.takeException(), isNull);
        // Reuse the same mounted tiles after rotation/resizing.
        await tester.binding.setSurfaceSize(
          Size(width == 320 ? 600 : 320, 900),
        );
        await tester.pumpAndSettle();
        await revealInSheet(tester, pokemon);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a large ability list builds Pokemon lazily', (tester) async {
    data = abilityFixture(
      species: [
        for (var id = 1; id <= 200; id++)
          abilitySpecies(id, id, 'Pokemon $id', [
            [0, 0],
            [4, 1],
            [0, 0],
          ]),
      ],
    );
    await openSheet(tester, 4, index: 1);
    expect(find.byType(PokemonTile).evaluate().length, lessThan(30));
    final scrollable = find.descendant(
      of: find.byType(AbilityModal),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Pokemon 200'),
      500,
      scrollable: scrollable,
      maxScrolls: 100,
    );
    await tester.pumpAndSettle();
    expect(find.text('Pokemon 200'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ability sections pin below the title and survive long/short switches',
    (tester) async {
      data = abilityFixture(
        species: [
          for (var id = 1; id <= 30; id++)
            abilitySpecies(id, id, 'Normal Pokemon $id', [
              [0, 0],
              [4, 1],
              [0, 0],
            ]),
          abilitySpecies(100, 100, 'Hidden Pokemon', [
            [4, 1],
            [5, 0],
            [0, 0],
          ]),
        ],
      );
      await openSheet(tester, 4, index: 1);
      await expandSheet(tester);
      final scrollable = inAbilitySheet(find.byType(Scrollable));
      await tester.drag(scrollable, const Offset(0, -650));
      await tester.pumpAndSettle();
      final buttons = find.byKey(const ValueKey('ability-method-buttons'));
      final header = find.descendant(
        of: find.byType(PinnedHeaderSliver).first,
        matching: find.byType(MeasureSize),
      );
      final titleBottom = tester.getBottomLeft(header).dy;
      expect(tester.getTopLeft(buttons).dy, closeTo(titleBottom, 1));
      for (final label in ['Hidden', 'Normal']) {
        await tester.tap(inAbilitySheet(find.text(label)));
        for (var frame = 0; frame < 12; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          final sheet = tester.widget<DraggableScrollableSheet>(
            inAbilitySheet(find.byType(DraggableScrollableSheet)),
          );
          expect(sheet.controller!.size, closeTo(1, 0.001));
          expect(tester.getTopLeft(buttons).dy, closeTo(titleBottom, 1));
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('CustomModal opens and dismisses its child content', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const CustomModal(
                  title: 'Existing modal',
                  child: Text('Existing content'),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Existing content'), findsOneWidget);
    Navigator.of(tester.element(find.byType(CustomModal))).pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final speciesId in [100, 1]) {
    testWidgets('Pokemon $speciesId info opens the indexed alternate ability', (
      tester,
    ) async {
      data.caps.add(
        DexCaps(id: 0, name: 'Brock', normalCap: 15, hardcoreCap: 15),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: CustomThemeData.data,
          home: Scaffold(
            body: PokemonInfoPage(
              data: data,
              species: data.species[speciesId]!,
              colors: const [
                Color(0xff223322),
                Color(0xff446644),
                Color(0xff669966),
                Color(0xff99bb99),
                Color(0xffccddcc),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Shell Armor'), findsOneWidget);
      final infoButton = find
          .ancestor(
            of: find.text('Shell Armor'),
            matching: find.byType(GestureDetector),
          )
          .first;
      await tester.tap(infoButton);
      await tester.pumpAndSettle();
      final modal = tester.widget<AbilityModal>(find.byType(AbilityModal));
      expect(modal.entry.key, (4, 1));
      expect(await allSpecies(tester), [100, 2]);
      expect(tester.takeException(), isNull);
    });
  }
}
