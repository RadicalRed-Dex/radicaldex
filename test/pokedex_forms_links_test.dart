import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/router/router.dart';
import 'package:radicaldex/screens/area_page.dart';
import 'package:radicaldex/screens/categories/battle_simulator.dart';
import 'package:radicaldex/screens/categories/care_packages.dart';
import 'package:radicaldex/screens/categories/codes.dart';
import 'package:radicaldex/screens/categories/pokedex.dart';
import 'package:radicaldex/screens/pokemon_page.dart';
import 'package:radicaldex/screens/raid_den_page.dart';
import 'package:radicaldex/screens/settings_page.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/move_catalog.dart';
import 'package:radicaldex/services/pokedex_forms.dart';
import 'package:radicaldex/services/raid_catalog.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/move_modal.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/models/display_options.dart';

import 'support/catalog_builder.dart';

void main() {
  final jsonPath = Platform.environment['RADICALDEX_CATALOG_JSON'];
  late DexData data;

  group('Pokédex filters and catalog links', skip: jsonPath == null, () {
    setUpAll(() {
      data = publishedCatalog(jsonPath!);
    });

    test('forms keep genuine species and one representative per family', () {
      final forms = PokedexForms.fromData(data);
      PokedexForm form(String name) => forms.of(
        data.species.values.singleWhere((row) => row.name == name).id,
      );
      for (final name in [
        'Charizard',
        'Aegislash-Shield',
        'Chillet',
        'Furret',
        'Meganium',
        'Ho-Oh',
      ]) {
        expect(form(name), PokedexForm.base, reason: name);
      }
      for (final name in [
        'Charizard-Mega-X',
        'Charizard-Mega-Y',
        'Necrozma-Ultra',
      ]) {
        expect(form(name), PokedexForm.mega, reason: name);
      }
      for (final name in [
        'Rattata-Alola',
        'Aegislash-Blade',
        'Kyogre-Primal',
      ]) {
        expect(form(name), PokedexForm.alternate, reason: name);
      }
    });

    Future<void> prepare(WidgetTester tester) async {
      final dir = (await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('radicaldex_links_');
        Hive.init(dir.path);
        await Hive.openBox<bool>(CaughtPokemon.boxName, bytes: Uint8List(0));
        await Hive.openBox<bool>(
          CaughtPokemon.shinyBoxName,
          bytes: Uint8List(0),
        );
        await Hive.openBox<String>(Settings.boxName, bytes: Uint8List(0));
        return dir;
      }))!;
      addTearDown(() async {
        await Hive.close();
        await dir.delete(recursive: true);
      });
      await CatalogStore().setDexData(
        DexData.fromJson(data.source.json, data.source.sprites),
      );
      await CatalogStore().markCurrentRevision();
    }

    testWidgets('two type filters keep Pokémon with both types', (
      tester,
    ) async {
      await prepare(tester);
      Future<Set<String>> names(int first, int second) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PokedexPage(
                data: data,
                search: 'Charizard',
                sortType: SortType.id,
                sortOrder: SortOrder.ascending,
                filterType: first,
                secondFilterType: second,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        return tester
            .widgetList<PokemonTile>(find.byType(PokemonTile))
            .map((tile) => tile.species.name)
            .toSet();
      }

      const flying = 2, fire = 10, dragon = 16;
      expect(await names(fire, dragon), {'Charizard-Mega-X'});
      // The order of the two columns does not matter.
      expect(await names(dragon, fire), {'Charizard-Mega-X'});
      expect(await names(-1, flying), {'Charizard', 'Charizard-Mega-Y'});
    });

    testWidgets('settings persist separately and list filtering is live', (
      tester,
    ) async {
      await prepare(tester);
      await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
      await tester.tap(find.byKey(const ValueKey('hide-mega-setting')));
      await tester.pumpAndSettle();
      expect(Settings.flag(SettingKey.hideMega), isTrue);
      expect(Settings.flag(SettingKey.hideAltForms), isFalse);

      Future<void> showList(String search, {Set<int>? speciesIds}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PokedexPage(
                data: data,
                search: search,
                sortType: SortType.id,
                sortOrder: SortOrder.ascending,
                filterType: -1,
                speciesIds: speciesIds,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Set<String> names() => tester
          .widgetList<PokemonTile>(find.byType(PokemonTile))
          .map((tile) => tile.species.name)
          .toSet();

      await showList('Charizard');
      expect(names(), {'Charizard'});
      await showList('Rattata');
      expect(names(), {'Rattata', 'Rattata-Alola'});
      await Settings.setFlag(SettingKey.hideAltForms, true);
      await tester.pumpAndSettle();
      expect(names(), {'Rattata'});
      await showList('162');
      expect(names(), {'Furret', 'Chillet'});
      final alola = data.species.values.singleWhere(
        (row) => row.name == 'Rattata-Alola',
      );
      await showList('', speciesIds: {alola.id});
      expect(names(), {'Rattata-Alola'});
      await Settings.setFlag(SettingKey.hideMega, false);
      await showList('Charizard');
      expect(names(), {'Charizard', 'Charizard-Mega-X', 'Charizard-Mega-Y'});
      expect(Settings.flag(SettingKey.hideAltForms), isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'links open the intended destination with the source retained on back',
      (tester) async {
        await prepare(tester);
        final router = AppRouter().router;
        addTearDown(router.dispose);
        await tester.binding.setSurfaceSize(const Size(390, 820));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp.router(routerConfig: router, theme: CustomThemeData.data),
        );
        await tester.pumpAndSettle();

        final den = RaidCatalog.fromData(data).entries
            .firstWhere((entry) => entry.areaId == '3-20' && entry.stars == 2);
        final boss = den.bosses[1];
        unawaited(router.push(raidPath(den, speciesId: boss.species.id)));
        await tester.pumpAndSettle();
        expect(find.byType(RaidDenPage), findsOneWidget);
        expect(
          tester.widget<PokemonTile>(find.byType(PokemonTile)).species.id,
          boss.species.id,
        );
        await tester.tap(find.text('Route 2'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<AreaPage>(find.byType(AreaPage)).initialSection,
          AreaSection.pokemon,
        );
        router.pop();
        await tester.pumpAndSettle();
        expect(find.byType(RaidDenPage), findsOneWidget);
        router.pop();
        await tester.pumpAndSettle();

        unawaited(router.push(codePath('SO2Toxic')));
        await tester.pumpAndSettle();
        expect(find.text('SO2Toxic'), findsOneWidget);
        expect(find.text('DexAll'), findsNothing);
        if (data.source.json['carePackages'] != null) {
          await tester.tap(find.text('View Care Packages'));
          await tester.pumpAndSettle();
          expect(find.byType(CarePackagesPage), findsOneWidget);
          router.pop();
          await tester.pumpAndSettle();
          expect(find.byType(CodesPage), findsOneWidget);
        }
        router.pop();
        await tester.pumpAndSettle();

        unawaited(router.push(battleSimulatorPath(rewards: true)));
        await tester.pumpAndSettle();
        expect(find.byType(BattleSimulatorPage), findsOneWidget);
        expect(find.text('Win streak reward'), findsOneWidget);
        router.pop();
        await tester.pumpAndSettle();

        final catalog = MoveCatalog.fromData(data);
        final candidates = data.moves.values.where(
          (move) => catalog
              .learnersFor(move.id)
              .tutor
              .any((group) => group.areaIndex != null),
        );
        final move = candidates.first;
        final expected = catalog
            .learnersFor(move.id)
            .tutor
            .firstWhere((group) => group.areaIndex != null);
        unawaited(
          showMoveModal(
            tester.element(find.byType(PokedexPage)),
            data: data,
            move: move,
          ),
        );
        await tester.pumpAndSettle();
        tester
            .widget<DraggableScrollableSheet>(
              find.byType(DraggableScrollableSheet),
            )
            .controller!
            .jumpTo(1);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tutor'));
        await tester.pumpAndSettle();
        final tutor = find
            .descendant(
              of: find.byType(MoveModal),
              matching: find.text(expected.areaName!),
            )
            .first;
        await tester.ensureVisible(tutor);
        await tester.pumpAndSettle();
        await tester.tap(tutor.hitTestable());
        await tester.pumpAndSettle();
        final area = tester.widget<AreaPage>(find.byType(AreaPage));
        expect(area.initialSection, AreaSection.tutors);
        expect(area.areaIndex, expected.areaIndex);
        router.pop();
        await tester.pumpAndSettle();
        router.pop();
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(PokedexPage));
        unawaited(showItemModal(context, data: data, item: data.items[72]!));
        await tester.pumpAndSettle();
        if (data.source.json['carePackages'] != null) {
          tester
              .widget<DraggableScrollableSheet>(
                find.byType(DraggableScrollableSheet),
              )
              .controller!
              .jumpTo(1);
          await tester.pumpAndSettle();
          final source = find.text('Cerulean City').first;
          await tester.ensureVisible(source);
          await tester.pumpAndSettle();
          await tester.tap(source.hitTestable());
          await tester.pumpAndSettle();
          expect(find.byType(CarePackagesPage), findsOneWidget);
          expect(find.text('306x Ability Pill'), findsOneWidget);
          router.pop();
          await tester.pumpAndSettle();
        }
        router.pop();
        await tester.pumpAndSettle();

        unawaited(router.push('/pokemons/${boss.species.id}'));
        await tester.pumpAndSettle();
        expect(find.byType(PokemonPage), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
