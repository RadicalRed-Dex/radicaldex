import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/router/router.dart';
import 'package:radicaldex/screens/trainer_page.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/battle_simulator.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/trainer_dex.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/trainer_dex_fixture.dart';

/// The trainer pages open from their links, so the back stack and deep links
/// work as for the other pages.
void main() {
  late DexData data;
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_routes_');
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName, bytes: Uint8List(0));
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName, bytes: Uint8List(0));
    await Hive.openBox<String>(Settings.boxName, bytes: Uint8List(0));
    CatalogStore().useMemoryCatalog();
    data = trainerDexFixture();
    await CatalogStore().setDexData(data);
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> open(WidgetTester tester, String location) async {
    final router = AppRouter().router;
    addTearDown(router.dispose);
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp.router(routerConfig: router, theme: CustomThemeData.data),
    );
    await tester.pumpAndSettle();
    unawaited(router.push(location));
    await tester.pumpAndSettle();
  }

  testWidgets('an area battle opens from its link', (tester) async {
    final trainers = AreaTrainerCatalog(data);
    final index = data.areas.indexWhere(
      (area) => trainers.groupsForArea(area, mode: GameMode.normal).isNotEmpty,
    );
    final battle = trainers
        .groupsForArea(data.areas[index], mode: GameMode.normal)
        .first
        .battles
        .first;
    await open(tester, areaTrainerPath(index, battle.id, GameMode.normal));
    final page = tester.widget<TrainerPage>(find.byType(TrainerPage));
    expect(page.entry.id, battle.id);
    expect(page.entry.areaId, data.areas[index].id);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a Trainer Dex entry opens from its link', (tester) async {
    final entry = TrainerDexCatalog.fromData(data).entries.first;
    await open(tester, trainerDexPath(entry.areaId, entry.id, GameMode.normal));
    expect(
      tester.widget<TrainerPage>(find.byType(TrainerPage)).entry.id,
      entry.id,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a Battle Simulator opponent opens from its link', (
    tester,
  ) async {
    final opponent = BattleSimulatorCatalog.read(data)!
        .opponentGroups(false)
        .first;
    await open(
      tester,
      simulatorOpponentPath(opponent.trainerIds.first, hardcore: false),
    );
    final page = tester.widget<TrainerPage>(find.byType(TrainerPage));
    expect(page.simulatorTeams.map((team) => team.id), [
      for (final team in opponent.teams) team.id,
    ]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an unknown battle shows a message', (tester) async {
    await open(tester, trainerDexPath('nowhere', 'missing', GameMode.normal));
    expect(find.text('Battle not found.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
