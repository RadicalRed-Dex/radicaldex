import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/router/router.dart';
import 'package:radicaldex/screens/categories/battle_simulator.dart';
import 'package:radicaldex/screens/categories/care_packages.dart';
import 'package:radicaldex/screens/categories/codes.dart';
import 'package:radicaldex/screens/trainer_page.dart';
import 'package:radicaldex/services/battle_simulator.dart';
import 'package:radicaldex/services/care_packages.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/trainer_dex.dart';
import 'package:radicaldex/widgets/custom_drawer.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

import 'support/catalog_builder.dart';

void main() {
  final path = Platform.environment['RADICALDEX_CATALOG_JSON'];
  late DexData data;
  final canTest =
      path != null &&
      (jsonDecode(File(path).readAsStringSync()) as Map).containsKey(
        'carePackages',
      );

  group('Battle Simulator and Care Packages', skip: !canTest, () {
    setUpAll(() {
      data = publishedCatalog(path!);
    });

    test(
      'all simulator opponents keep their exact membership and mode teams',
      () {
        final sim = BattleSimulatorCatalog.read(data)!;
        expect(sim.unlock, 'After entering the Hall of Fame');
        final normal = sim.opponents(false).expand((entry) => entry).toList();
        final hard = sim.opponents(true).expand((entry) => entry).toList();
        Set<int> ids(Iterable<TrainerDexEntry> entries) => {
          for (final entry in entries) entry.battle.trainers.single.id,
        };
        expect(ids(normal), hasLength(29));
        expect(ids(hard), hasLength(32));
        expect(ids(hard).difference(ids(normal)), {216, 349, 432});
        final lorelei = sim
            .opponents(true)
            .singleWhere(
              (teams) =>
                  teams.any((entry) => entry.battle.trainers.single.id == 77),
            );
        expect(ids(lorelei), {77, 78});
        expect(lorelei.every((entry) => entry.battle.rules.isEmpty), isTrue);
        expect(sim.shop, hasLength(16));
        expect(sim.streakRewards.single.speciesId, 1312);
      },
    );

    test(
      'care packages use unique grants and the confirmed mode restrictions',
      () {
        final care = CarePackageCatalog.read(data)!;
        expect(care.pickups, hasLength(16));
        expect(care.pickups.last.areaId, '4-0');
        expect(care.pickups.expand((p) => p.items), hasLength(136));
        expect(care.recoversEarlierPackages, isTrue);
        List<CarePackageItem> items(String area) =>
            care.pickups.singleWhere((p) => p.areaId == area).items;
        final cerulean = items('3-3');
        expect(cerulean.singleWhere((r) => r.item.id == 72).quantity, 306);
        expect(
          cerulean.singleWhere((r) => r.item.id == 703).condition,
          'Unavailable in Hardcore',
        );
        expect(
          items('3-7').singleWhere((r) => r.item.id == 719).condition,
          'Unavailable in Restricted or Hardcore',
        );
        expect(
          items('5-1').single.condition,
          'Hardcore · No Fairy-type Pokémon in your party (including Mega Evolutions)',
        );
        expect(items('3-20').map((r) => r.item.id), isNot(contains(72)));
        expect(items('3-2').map((r) => r.item.id), isNot(contains(641)));
      },
    );

    testWidgets(
      'Other opens both pages, trainer details, reward tabs and care search',
      (tester) async {
        final directory = (await tester.runAsync(() async {
          final path = await Directory.systemTemp.createTemp(
            'radicaldex_other_',
          );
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
        await store.setDexData(data);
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

        Future<void> openOther(String name) async {
          await tester.tap(find.byIcon(Icons.menu));
          await tester.pumpAndSettle();
          final drawer = find.byType(CustomDrawer);
          final scroll = find.descendant(
            of: drawer,
            matching: find.byType(Scrollable),
          );
          final other = find.descendant(
            of: drawer,
            matching: find.text('Other'),
          );
          await tester.scrollUntilVisible(other, 80, scrollable: scroll);
          final tile = find.ancestor(
            of: other,
            matching: find.byType(ExpansionTile),
          );
          if (!tester.widget<ExpansionTile>(tile).initiallyExpanded) {
            // The notice under the drawer list can hide a built entry.
            await tester.ensureVisible(other);
            await tester.pumpAndSettle();
            await tester.tap(other);
            await tester.pumpAndSettle();
          }
          final entry = find.descendant(of: drawer, matching: find.text(name));
          await tester.scrollUntilVisible(entry, 80, scrollable: scroll);
          await tester.pumpAndSettle();
          // The notice under the drawer list can hide a built entry.
          await tester.ensureVisible(entry);
          await tester.pumpAndSettle();
          await tester.tap(entry.hitTestable());
          await tester.pumpAndSettle();
        }

        await openOther('Battle Simulator');
        expect(find.byType(BattleSimulatorPage), findsOneWidget);
        await tester.tap(find.text('Hardcore'));
        await tester.pumpAndSettle();
        final brock = find.byKey(const ValueKey('simulator:56:0'));
        final simulatorScroll = find.descendant(
          of: find.byType(BattleSimulatorPage),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(brock, 80, scrollable: simulatorScroll);
        await tester.pumpAndSettle();
        await tester.tap(brock.hitTestable());
        await tester.pumpAndSettle();
        expect(find.byType(TrainerPage), findsOneWidget);
        expect(find.text('Battle Simulator · Hardcore'), findsOneWidget);
        expect(Settings.flag(SettingKey.hardcore), isFalse);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rewards'));
        await tester.pumpAndSettle();
        expect(find.text('Normal · 8 consecutive wins'), findsOneWidget);
        expect(find.text('Hardcore · 6 consecutive wins'), findsOneWidget);

        await openOther('Care Packages');
        expect(find.byType(CarePackagesPage), findsOneWidget);
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Ability Pill');
        await tester.pumpAndSettle();
        expect(find.text('306x Ability Pill'), findsOneWidget);
        expect(find.text('Cerulean City'), findsOneWidget);
        expect(find.text('Route 2'), findsNothing);
        await tester.tap(find.text('Activate with SO2Toxic'));
        await tester.pumpAndSettle();
        expect(find.byType(CodesPage), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
