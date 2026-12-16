import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/screens/categories/trainerdex.dart';
import 'package:radicaldex/screens/trainer_page.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/trainer_dex.dart';
import 'package:radicaldex/widgets/area_trainer_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/widgets/trainer_pokemon_card.dart';

import 'support/trainer_dex_fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/models/display_options.dart';

void main() {
  late Directory directory;
  late DexData data;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('trainer_dex_');
    Hive.init(directory.path);
    // Scroll callbacks save preferences without awaiting the file write.
    // Keep widget tests in memory; disk persistence is checked separately.
    await Hive.openBox<String>(Settings.boxName, bytes: Uint8List(0));
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    CatalogStore().useMemoryCatalog();
  });
  setUp(() async {
    await Hive.box<String>(Settings.boxName).clear();
    data = trainerDexFixture();
    await CatalogStore().setDexData(data);
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester, {
    String? search,
    double width = 400,
    double scale = 1,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // The Trainer Dex route of the app, which the tiles open.
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: TrainerDexPage(data: data, search: search),
          ),
        ),
        GoRoute(
          path: '/trainers/:areaId/:id',
          builder: (_, state) => TrainerPage(
            data: data,
            entry: TrainerDexCatalog.find(
              data,
              state.pathParameters['areaId']!,
              state.pathParameters['id']!,
              mode: GameMode.values.byName(state.uri.queryParameters['mode']!),
            )!,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: CustomThemeData.data,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'trainer details use global mode and keep stats visible in list layout',
    (tester) async {
      Future<void> openBrock() async {
        final tile = find.widgetWithText(AreaTrainerTile, 'Leader Brock').first;
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pumpAndSettle();
      }

      await pump(tester, search: 'Pewter City Gym', width: 320, scale: 1.3);
      await openBrock();
      final page = find.byType(TrainerPage);
      final cards = find.byType(TrainerPokemonCard);
      void expectSpaciousStats(Finder card) {
        for (final label in ['HP', 'Atk', 'Def', 'SpA', 'SpD', 'Spe']) {
          final caption = find.descendant(of: card, matching: find.text(label));
          final cell = find.ancestor(
            of: caption,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container &&
                  (widget.constraints?.minHeight ?? 0) >= 56 &&
                  widget.constraints!.hasTightWidth,
            ),
          );
          expect(cell, findsOneWidget);
          expect(tester.getSize(cell).height, greaterThanOrEqualTo(56));
        }
      }

      expect(page, findsOneWidget);
      expect(cards, findsOneWidget);
      expectSpaciousStats(cards.first);
      expect(find.byKey(const ValueKey(('trainer-member', 0))), findsOneWidget);
      expect(find.text('Compact'), findsNothing);
      expect(find.text('Default'), findsNothing);
      expect(find.text('Hardcore'), findsNothing);
      expect(find.text('4 Pokémon'), findsOneWidget);

      await Settings.setTrainerPageLayout(TrainerPageLayout.list);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey(('trainer-member', 0))), findsNothing);
      expect(find.text('Stats · IV / EV'), findsNothing);
      final firstCard = cards.first;
      expectSpaciousStats(firstCard);
      final iv = find.descendant(of: firstCard, matching: find.text('IV'));
      await tester.ensureVisible(iv);
      await tester.tap(iv);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: firstCard, matching: find.text('31')),
        findsWidgets,
      );

      Navigator.of(tester.element(page)).pop();
      await tester.pumpAndSettle();
      await Settings.setFlag(SettingKey.hardcore, true);
      await tester.pumpAndSettle();
      await openBrock();
      expect(find.text('6 Pokémon'), findsOneWidget);
      expect(find.text('Default'), findsNothing);
      expect(find.text('Hardcore'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('the Pokémon sprite and level both open its dex entry', (
    tester,
  ) async {
    final brock = TrainerDexCatalog.fromData(data).entries
        .firstWhere((entry) => entry.battle.trainers.first.id == 414);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => TrainerPage(data: data, entry: brock),
        ),
        GoRoute(
          path: '/pokemons/:id',
          builder: (_, state) => Scaffold(
            body: Text('Pokémon entry ${state.pathParameters['id']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(routerConfig: router, theme: CustomThemeData.data),
    );
    await tester.pumpAndSettle();

    final cards = find.byType(TrainerPokemonCard);
    final first = cards.first;
    final member = tester.widget<TrainerPokemonCard>(first).pokemon;
    final destination = find.text('Pokémon entry ${member.species!.id}');
    await tester.tap(
      find.descendant(of: first, matching: find.byType(TrainerSprite)),
    );
    await tester.pumpAndSettle();
    expect(destination, findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await Settings.setTrainerPageLayout(TrainerPageLayout.list);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: first, matching: find.text(member.levelLabel)).first,
    );
    await tester.pumpAndSettle();
    expect(destination, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test(
    'trainer scroll preferences survive closing and reopening the disk box',
    () async {
      await Hive.box<String>(Settings.boxName).close();
      try {
        var settings = await Hive.openBox<String>(Settings.boxName);
        await Settings.setTrainerDexPosition('chapter:17', 37.5, stageId: 17);
        final saved = Settings.trainerDexPosition;
        await settings.close();
        settings = await Hive.openBox<String>(Settings.boxName);
        expect(Settings.trainerDexPosition, saved);
        expect(saved, (anchor: 'chapter:17', offset: 37.5, stageId: 17));
      } finally {
        if (Hive.isBoxOpen(Settings.boxName)) {
          await Hive.box<String>(Settings.boxName).close();
        }
        await Hive.openBox<String>(Settings.boxName, bytes: Uint8List(0));
      }
    },
  );

  testWidgets(
    'tiles show the zone, allow only starter conditions and keep the index on the right',
    (tester) async {
      await pump(tester);
      final tile = find.byType(AreaTrainerTile).first;
      expect(
        find.descendant(of: tile, matching: find.text("Pallet Town Oak's Lab")),
        findsOneWidget,
      );
      for (final trainerTile in tester.widgetList<AreaTrainerTile>(
        find.byType(AreaTrainerTile),
      )) {
        expect(trainerTile.conditions, isNotNull);
        expect(
          trainerTile.conditions,
          everyElement(matches(RegExp('starter', caseSensitive: false))),
        );
      }
      expect(find.byKey(const ValueKey('area-battle-effects')), findsNothing);
      expect(
        tester
            .getCenter(find.byKey(const ValueKey(('trainer-chapter-index', 0))))
            .dx,
        greaterThan(tester.getRect(tile).right),
      );
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(TrainerPage), findsOneWidget);
      Navigator.of(tester.element(find.byType(TrainerPage))).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'chapter jump and scroll survive disposal and remounting the page',
    (tester) async {
      await pump(tester);
      await tester.tap(
        find.byKey(const ValueKey(('trainer-chapter-index', 17))),
      );
      await tester.pumpAndSettle();
      final scroll = find.descendant(
        of: find.byType(TrainerDexPage),
        matching: find.byType(CustomScrollView),
      );
      await tester.drag(scroll, const Offset(0, -230));
      await tester.pumpAndSettle();
      final saved = Settings.trainerDexPosition;
      expect(saved.stageId, 17);
      expect(saved.anchor, isNotNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await pump(tester);
      final restored = Settings.trainerDexPosition;
      expect(restored.anchor, saved.anchor);
      expect(restored.offset, closeTo(saved.offset, 1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'show-all refreshes a search and renders optional cards with dashed borders',
    (tester) async {
      await pump(tester, search: 'Janice');
      expect(find.byType(AreaTrainerTile), findsNothing);
      await tester.runAsync(
        () => Settings.setFlag(SettingKey.showAllTrainers, true),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AreaTrainerTile), findsWidgets);
      expect(
        tester
            .widgetList<AreaTrainerTile>(find.byType(AreaTrainerTile))
            .every((t) => t.dashed),
        isTrue,
      );
      expect(find.text('Optional'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('chapter index fits narrow enlarged text and refreshes HC caps', (
    tester,
  ) async {
    await pump(tester, width: 320, scale: 1.6);
    expect(find.text('15'), findsOneWidget);
    await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
    await tester.pumpAndSettle();
    expect(find.text('16'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
