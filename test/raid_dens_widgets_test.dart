import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/router/router.dart';
import 'package:radicaldex/screens/categories/raid_dex.dart';
import 'package:radicaldex/screens/raid_den_page.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/raid_catalog.dart';
import 'package:radicaldex/widgets/custom_drawer.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

import 'support/catalog_builder.dart';

void main() {
  final fullPath = Platform.environment['RADICALDEX_CATALOG_JSON'];
  test(
    'all dens are grouped by rank in area order and retain each loot slot',
    () {
      final data = publishedCatalog(fullPath!);
      final catalog = RaidCatalog.fromData(data);
      expect(catalog.entries, hasLength(130));
      expect(catalog.entries.map((den) => den.areaId).toSet(), hasLength(26));
      final areaOrder = data.source.areaOrder;
      for (var stars = 1; stars <= 6; stars++) {
        final dens = catalog.entries.where((den) => den.stars == stars);
        final indexes = dens.map((d) => areaOrder.indexOf(d.areaId)).toList();
        expect(indexes, [...indexes]..sort());
      }
      final route2 = catalog.variantsFor('3-20');
      expect(route2.map((den) => den.stars), [1, 2, 3, 4, 5, 6]);
      expect(route2.last.levelRange, (80, 89));
      expect(route2.map((den) => den.requirement), [
        '1–2 Gym Badges',
        '2–4 Gym Badges',
        '4–5 Gym Badges',
        '5–7 Gym Badges',
        '7 or more Gym Badges',
        'After Entering the Hall of Fame',
      ]);
      final bands = catalog.bandsFor('3-20');
      expect(bands.map((band) => (band.minStars, band.maxStars)), [
        (1, 3),
        (4, 6),
      ]);
      expect(bands.first.tiers.map((den) => den.levelRange), [
        (20, 24),
        (28, 31),
        (44, 49),
      ]);
      expect(bands.last.tiers.map((den) => den.levelRange), [
        (59, 67),
        (75, 79),
        (80, 89),
      ]);
      expect(route2.first.bosses.first.loot.map((slot) => slot.probability), [
        100,
        80,
        80,
        50,
        50,
        30,
        30,
        25,
        25,
        5,
        4,
        1,
      ]);
      final slots = route2.first.bosses.first.loot;
      expect(slots[10].item.id, slots[11].item.id);
    },
    skip: fullPath == null
        ? 'Set RADICALDEX_CATALOG_JSON to data.json.'
        : false,
  );

  testWidgets(
    'Other opens a raid, and boss and star range selections update the loot',
    (tester) async {
      final directory = (await tester.runAsync(() async {
        final path = await Directory.systemTemp.createTemp('radicaldex_raids_');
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
      final payload = sourcePayload();
      payload['raids'] = [
        {
          'id': '3-20:1',
          'areaId': '3-20',
          'stars': 1,
          'pokemon': [
            {
              'speciesId': 127,
              'loot': [
                {'itemId': 2, 'probabilityPercent': 80},
                {'itemId': 2, 'probabilityPercent': 1},
              ],
            },
            {
              'speciesId': 109,
              'loot': [
                {'itemId': 108, 'probabilityPercent': 30},
              ],
            },
          ],
        },
        for (var stars = 2; stars <= 6; stars++)
          {
            'id': '3-20:$stars',
            'areaId': '3-20',
            'stars': stars,
            'pokemon': [
              {
                'speciesId': 109,
                'loot': [
                  {'itemId': 2, 'probabilityPercent': stars <= 3 ? 25 : 24},
                  if (stars > 3) {'itemId': 2, 'probabilityPercent': 1},
                ],
              },
            ],
          },
      ];
      final store = CatalogStore();
      await store.setDexData(catalogOf(payload));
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
      expect(
        find.descendant(of: drawer, matching: find.text('v4.1')),
        findsOneWidget,
      );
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
      final menuEntry = find.descendant(
        of: drawer,
        matching: find.text('Raid Dens'),
      );
      await tester.scrollUntilVisible(menuEntry, 96, scrollable: drawerScroll);
      await tester.pumpAndSettle();
      // The notice under the drawer list can hide a built entry.
      await tester.ensureVisible(menuEntry);
      await tester.pumpAndSettle();
      await tester.tap(menuEntry);
      await tester.pumpAndSettle();
      expect(find.byType(RaidDexPage), findsOneWidget);
      expect(find.text('1–2 Gym Badges'), findsOneWidget);
      expect(find.byIcon(Icons.bolt_rounded), findsNothing);
      await tester.tap(find.byKey(const ValueKey(('raid-den', '3-20', 1))));
      await tester.pumpAndSettle();

      expect(find.byType(RaidDenPage), findsOneWidget);
      expect(find.text('Route 2'), findsOneWidget);
      expect(find.text('Lv. 20–24'), findsOneWidget);
      expect(find.byType(PokemonTile), findsOneWidget);
      expect(find.text('Raid Loot'), findsNothing);
      expect(find.byType(ChoiceChip), findsNWidgets(3));
      List<int?> lootOdds() => tester
          .widgetList<ItemTile>(find.byType(ItemTile))
          .map((tile) => tile.probability)
          .toList();
      expect(lootOdds(), [80, 1]);
      await tester.tap(find.byKey(const ValueKey(('raid-boss', 109))));
      await tester.pumpAndSettle();
      expect(find.text('Koffing'), findsOneWidget);
      expect(lootOdds(), [30]);
      await tester.tap(find.byKey(const ValueKey(('raid-tier', 2, 3))));
      await tester.pumpAndSettle();
      expect(find.text('2★ · Lv. 28–31'), findsOneWidget);
      expect(find.text('3★ · Lv. 44–49'), findsOneWidget);
      expect(find.text('Koffing'), findsOneWidget);
      expect(lootOdds(), [25]);
      await tester.tap(find.byKey(const ValueKey(('raid-tier', 4, 6))));
      await tester.pumpAndSettle();
      expect(find.text('4★ · Lv. 59–67'), findsOneWidget);
      expect(find.text('5★ · Lv. 75–79'), findsOneWidget);
      expect(find.text('6★ · Lv. 80–89'), findsOneWidget);
      expect(lootOdds(), [24, 1]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
