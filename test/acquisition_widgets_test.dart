import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/screens/categories/itemdex.dart';
import 'package:radicaldex/services/ability_catalog.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/ability_modal.dart';
import 'package:radicaldex/widgets/area_pokemon_tile.dart';
import 'package:radicaldex/widgets/area_trade_tile.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/item_value_pill.dart';
import 'package:radicaldex/widgets/pokemon_evolution_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/acquisition_fixture.dart';
import 'support/catalog_builder.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

void main() {
  late Directory directory;
  late DexData data;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp(
      'radicaldex_acquisitions_',
    );
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
    CatalogStore().useMemoryCatalog();
  });
  setUp(() async {
    data = acquisitionFixture();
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
    WidgetTester tester,
    Widget child, {
    double width = 320,
    double scale = 2,
    bool scroll = true,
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
        home: Scaffold(
          body: scroll ? SingleChildScrollView(child: child) : child,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'fixed level replaces the rate and held item replaces the wild level range',
    (tester) async {
      final fixed = AreaCatalog.fromData(data).entries.first.pokemon
          .singleWhere((g) => g.label == 'Interact')
          .encounters
          .single;
      await mount(tester, AreaPokemonTile(data: data, encounter: fixed));
      expect(find.text('Lv. 70'), findsOneWidget);
      expect(find.text('Ultra Ball'), findsOneWidget);
      expect(find.byKey(const ValueKey('encounter-rate-pill')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (width, scale, horizontal) in [
    (400.0, 1.0, true),
    (320.0, 1.0, false),
    (400.0, 2.0, false),
  ]) {
    testWidgets('trade cards adapt at $width with text scale $scale', (
      tester,
    ) async {
      final trade = AreaCatalog.fromData(data).entries.first.pokemon
          .singleWhere((g) => g.label == 'Trade')
          .encounters
          .single;
      await mount(
        tester,
        AreaTradeTile(data: data, encounter: trade),
        width: width,
        scale: scale,
      );
      expect(find.text('Trade Bulbasaur for Ivysaur'), findsNothing);
      expect(find.text('Same level as the Pokémon you trade'), findsNothing);
      expect(find.text('Great Ball'), findsOneWidget);
      expect(find.text('GRASS'), findsNothing);
      final names = [find.text('Bulbasaur'), find.text('Ivysaur')];
      final cards = find.byType(
        horizontal ? PokemonEvolutionTile : AreaPokemonTile,
      );
      expect(cards, findsNWidgets(2));
      expect(
        tester.getSize(cards.at(0)).height,
        closeTo(tester.getSize(cards.at(1)).height, .01),
      );
      if (horizontal) {
        expect(
          tester.getCenter(names[0]).dx,
          lessThan(tester.getCenter(names[1]).dx),
        );
        expect(find.byIcon(Icons.arrow_forward), findsOneWidget);
        final slots = find.byKey(const ValueKey('evolution-trade-item-slot'));
        expect(slots, findsNWidgets(2));
        expect(
          tester.getSize(slots.at(0)).height,
          tester.getSize(slots.at(1)).height,
        );
        expect(tester.widget<Container>(slots.at(0)).decoration, isNull);
      } else {
        expect(
          tester.getCenter(names[0]).dy,
          lessThan(tester.getCenter(names[1]).dy),
        );
        expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
        expect(
          tester.widget<AreaPokemonTile>(cards.at(0)).reserveHeldItemSpace,
          isTrue,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'long trade names and held items keep equal-height evolution cards',
    (tester) async {
      final requested = copySpecies(
        data.species[1]!,
        name: 'A very long requested Pokémon name',
      );
      final received = copySpecies(
        data.species[2]!,
        name: 'Another long received Pokémon name',
      );
      final held = data.items[3]!;
      final item = DexItems(
        id: held.id,
        name: 'An exceptionally long held item name',
        description: held.description,
        sprite: held.sprite,
      );
      await mount(
        tester,
        AreaTradeTile(
          data: data,
          encounter: AreaEncounter(
            received,
            requestedSpecies: requested,
            heldItem: item,
          ),
        ),
        width: 400,
        scale: 1,
      );
      final cards = find.byType(PokemonEvolutionTile);
      expect(cards, findsNWidgets(2));
      expect(
        tester.getSize(cards.at(0)).height,
        closeTo(tester.getSize(cards.at(1)).height, .01),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('trades with no held item reserve both footer slots', (
    tester,
  ) async {
    await mount(
      tester,
      AreaTradeTile(
        data: data,
        encounter: AreaEncounter(
          data.species[2]!,
          requestedSpecies: data.species[1]!,
        ),
      ),
      width: 400,
      scale: 1,
    );
    final slots = find.byKey(const ValueKey('evolution-trade-item-slot'));
    expect(slots, findsNWidgets(2));
    expect(
      tester.getSize(slots.at(0)).height,
      tester.getSize(slots.at(1)).height,
    );
    for (final c in tester.widgetList<Container>(slots)) {
      expect(c.decoration, isNull);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('ordinary evolution cards keep their type footer', (
    tester,
  ) async {
    await mount(
      tester,
      PokemonEvolutionTile(
        species: data.species[1]!,
        sprites: data.sprites,
        types: data.types,
        sizeDivider: 2,
      ),
      width: 400,
      scale: 1,
    );
    expect(find.text('GRASS'), findsOneWidget);
    expect(find.text('POISON'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('evolution-trade-item-slot')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('price and probability pills have stable widths and ellipsis', (
    tester,
  ) async {
    await mount(
      tester,
      const Column(
        children: [
          ItemValuePill(text: '\$1,000,000,000'),
          ItemValuePill(text: '100% / 80% / 50%', probability: 100),
        ],
      ),
    );
    final pills = find.byType(ItemValuePill);
    expect(tester.getSize(pills.at(0)).width, 104);
    expect(tester.getSize(pills.at(1)).width, 76);
    for (final text in tester.widgetList<Text>(
      find.descendant(of: pills, matching: find.byType(Text)),
    )) {
      expect(text.overflow, TextOverflow.ellipsis);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('item sheet builds distant sources only during scroll', (
    tester,
  ) async {
    final payload = acquisitionPayload();
    final areas = (payload['areas'] as List).take(60).toList();
    payload['acquisitions'].add({
      'id': 'many-sources',
      'kind': 'item',
      'method': 'ground',
      'itemId': 3,
      'areaIds': [for (final area in areas) area['id']],
      'availability': [
        {'requirements': <dynamic>[]},
      ],
    });
    final catalog = catalogOf(payload);
    await mount(
      tester,
      ItemTile(data: catalog, item: catalog.items[3]!),
      width: 400,
      scale: 1,
      scroll: false,
    );
    await tester.tap(find.byType(ItemTile));
    await tester.pumpAndSettle();

    final first = find.text(areas.first['name'] as String);
    final last = find.text(areas.last['name'] as String);
    expect(first, findsOneWidget);
    expect(last, findsNothing);

    await tester.scrollUntilVisible(last, 320, maxScrolls: 30);
    expect(last.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('item sheet hides restricted held sources in HC', (tester) async {
    await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
    await mount(tester, ItemTile(item: data.items[703]!, data: data), scale: 1);
    await tester.tap(find.byType(ItemTile));
    await tester.pumpAndSettle();
    expect(find.text('Drifloon'), findsNothing);
    expect(find.text('Drifblim'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Items opens its modal lazily and shows the actual BP price', (
    tester,
  ) async {
    await mount(
      tester,
      ItemDexPage(search: data.items[1]!.name),
      scale: 1,
      scroll: false,
    );
    final tile = find.byKey(const ValueKey(1));
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('3 BP'), findsOneWidget);
    expect(find.text('Price'), findsOneWidget);
    expect(find.text('Base price'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ability sheet switches to the HC species list while already open',
    (tester) async {
      final sandStream = AbilityCatalog.fromData(data).entry(45, 0)!;
      await mount(
        tester,
        AbilityModal(data: data, entry: sandStream),
        scale: 1,
        scroll: false,
      );
      expect(
        AbilityCatalog.fromData(data)
            .pokemonFor(sandStream)
            .normal
            .map((s) => s.id),
        contains(248),
      );
      expect(find.text('No information provided.'), findsNothing);
      await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
      await tester.pumpAndSettle();
      expect(
        AbilityCatalog.fromData(
          data,
          mode: GameMode.hardcore,
        ).pokemonFor(sandStream).normal.map((s) => s.id),
        isNot(contains(248)),
      );
      expect(find.text('No information provided.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
