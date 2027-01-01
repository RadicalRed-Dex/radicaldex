import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/router/router.dart';
import 'package:radicaldex/screens/area_page.dart';
import 'package:radicaldex/screens/home.dart';
import 'package:radicaldex/services/api.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/imported_save.dart';
import 'package:radicaldex/services/pokedex_forms.dart';
import 'package:radicaldex/services/save_file.dart';
import 'package:radicaldex/services/trainer_dex.dart';
import 'package:radicaldex/widgets/custom_drawer.dart';
import 'package:radicaldex/widgets/area_trainer_tile.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/area_navigation_fixture.dart';
import 'support/trainer_dex_fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/models/display_options.dart';

import 'support/catalog_builder.dart';
import 'support/save_builder.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final store = CatalogStore();
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_page_cache_');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      pathChannel,
      (_) async => directory.path,
    );
  });

  tearDown(() async {
    await Hive.close();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(pathChannel, null);
    await directory.delete(recursive: true);
  });

  Future<void> prepare(DexData data, DexCategories page) async {
    await store.open(useStartupPage: true);
    await store.setDexData(data);
    await store.markCurrentRevision();
    await Settings.setLastCategory(page);
    expect(await store.prepareStartupPages(), isTrue);
    await Hive.close();
  }

  test(
    'offers Pokédex entries, forms, and shared sprites before the full load',
    () async {
      final full = trainerDexFixture();
      await prepare(full, DexCategories.pokedex);
      await store.open(useStartupPage: true);
      expect(store.tryGetDexData(), isNull);
      final page = store.startupPage!;
      final preview = page.data!;
      final visible = full.catalogSpecies.toList();
      expect(preview.catalogSpecies.map((p) => p.id), visible.map((p) => p.id));
      final forms = PokedexForms.fromData(full);
      for (final pokemon in visible) {
        final restored = preview.species[pokemon.id]!;
        expect(restored.name, pokemon.name);
        expect(restored.stats.toJson(), pokemon.stats.toJson());
        expect(page.forms!.of(pokemon.id), forms.of(pokemon.id));
      }
      for (final key in full.sprites.keys.take(5)) {
        expect(preview.sprites[key]!.image, full.sprites[key]!.image);
        expect(preview.sprites[key]!.shiny, full.sprites[key]!.shiny);
        expect(preview.sprites[key]!.color, full.sprites[key]!.color);
      }
      await store.ensureCatalogLoaded();
      expect(store.getDexData().source.json, full.source.json);
    },
  );

  testWidgets(
    'a Pokédex tile restored from the cache looks the same as with the full catalog',
    (tester) async {
      // The cache keeps its own copy of the species fields that the first page
      // shows. A field shown later by PokemonTile but missing from the cache
      // would only show up here.
      final full = trainerDexFixture();
      late DexData preview;
      await tester.runAsync(() async {
        await prepare(full, DexCategories.pokedex);
        await store.open(useStartupPage: true);
        preview = store.startupPage!.data!;
      });

      Future<List<Object?>> render(DexData data, int id) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: CustomThemeData.data,
            home: Material(
              child: PokemonTile(
                key: UniqueKey(),
                species: data.species[id]!,
                sprites: data.sprites,
                types: data.types,
                spriteFadeDuration: Duration.zero,
              ),
            ),
          ),
        );
        await tester.pump();
        return [
          for (final text in tester.widgetList<RichText>(find.byType(RichText)))
            text.text.toPlainText(),
          for (final image in tester.widgetList<Image>(find.byType(Image)))
            switch (image.image) {
              final MemoryImage memory => memory.bytes,
              final other => other.toString(),
            },
          for (final box in tester.widgetList<DecoratedBox>(
            find.byType(DecoratedBox),
          ))
            box.decoration.toString(),
        ];
      }

      final ids = preview.catalogSpecies.map((species) => species.id).toList();
      expect(ids, isNotEmpty);
      for (final id in ids) {
        final restored = preview.species[id]!, species = full.species[id]!;
        expect(
          [restored.dexID, restored.name, ...restored.type],
          [species.dexID, species.name, ...species.type],
        );
        expect(
          await render(preview, id),
          await render(full, id),
          reason: '$id',
        );
      }
      for (final type in full.types.values) {
        expect(preview.types[type.id]!.toJson(), type.toJson());
      }
      expect(
        preview.caps.map(
          (cap) => (cap.id, cap.name, cap.normalCap, cap.hardcoreCap),
        ),
        full.caps.map(
          (cap) => (cap.id, cap.name, cap.normalCap, cap.hardcoreCap),
        ),
      );
    },
  );

  List<Object> rows(TrainerDexCatalog catalog) => [
    for (final entry in catalog.entries)
      [
        entry.id,
        entry.badge,
        entry.stageId,
        entry.areaName,
        entry.conditions,
        for (final round in entry.battle.sequence)
          [
            round.id,
            round.format,
            for (final trainer in round.trainers)
              [
                trainer.id,
                trainer.name,
                trainer.isPartner,
                for (final member in trainer.pokemon)
                  [
                    member.displaySpeciesId,
                    member.levelLabel,
                    member.levelDescription,
                    member.shiny,
                  ],
              ],
          ],
      ],
  ];

  test(
    'restores Trainer Dex lists and filters in all four mode combinations',
    () async {
      final full = trainerDexFixture();
      await prepare(full, DexCategories.trainers);
      await Hive.openBox<String>(Settings.boxName, path: directory.path);
      for (final hardcore in [false, true]) {
        for (final minimal in [false, true]) {
          await Settings.setFlag(SettingKey.hardcore, hardcore);
          await Settings.setFlag(SettingKey.minimalGrinding, minimal);
          await store.open(useStartupPage: true);
          expect(store.tryGetDexData(), isNull);
          final expected = TrainerDexCatalog.fromData(
            full,
            mode: GameMode.of(hardcore: hardcore, minimalGrinding: minimal),
          );
          final restored = store.startupPage!.trainers!;
          expect(restored.entries, isNotEmpty);
          expect(rows(restored), rows(expected));
          expect(
            restored.search('rival').map((e) => e.id),
            expected.search('rival').map((e) => e.id),
          );
          expect(
            restored.chapters.values.map((c) => c.cap.title),
            expected.chapters.values.map((c) => c.cap.title),
          );
        }
      }
    },
  );

  test(
    'prepared trainer lists follow the imported species randomizer',
    () async {
      final payload = trainerDexPayload();
      payload['randomizer'] = jsonDecode(
        File('test/fixtures/randomizer.json').readAsStringSync(),
      );
      await prepare(catalogOf(payload), DexCategories.trainers);
      await store.open(useStartupPage: true);
      expect(store.startupPage?.trainers, isNotNull);
      await store.ensureCatalogLoaded();

      final data = store.getDexData();
      const mode = GameMode.normal;
      List<int> sprites(TrainerDexCatalog catalog, int trainerId) => catalog
          .entries
          .expand((entry) => entry.battle.sequence)
          .expand((battle) => battle.trainers)
          .firstWhere((trainer) => trainer.id == trainerId)
          .pokemon
          .map((member) => member.displaySpeciesId)
          .toList();

      final original = (await store.prepareTrainerList(data, mode))!;
      final save = SaveBuilder()..setFlag(SaveFlags.speciesRandomizer);
      await ImportedSave.import(save.build(), 'species.sav');

      expect(store.preparedTrainerList(data, mode), isNull);
      final randomized = (await store.prepareTrainerList(data, mode))!;
      final detail = TrainerDexCatalog.fromData(data, mode: mode);
      expect(sprites(randomized, 2), isNot(sprites(original, 2)));
      expect(sprites(randomized, 2), sprites(detail, 2));
      // Brock, Lass Anne and Gentleman Komodo keep their original teams.
      for (final id in [414, 4, 5]) {
        expect(sprites(randomized, id), sprites(original, id));
      }

      await ImportedSave.setApplyRandomizers(false);
      expect(store.preparedTrainerList(data, mode), same(original));
      await ImportedSave.setApplyRandomizers(true);
      expect(store.preparedTrainerList(data, mode), same(randomized));

      await Hive.close();
      await store.open(useStartupPage: true);
      expect(store.startupPage, isNull);
      expect(store.isCatalogLoaded, isTrue);
    },
  );

  test('ignores the prepared pages when the source has changed', () async {
    await prepare(trainerDexFixture(), DexCategories.pokedex);
    await store.open();
    final updated = trainerDexPayload();
    updated['species']['1']['name'] = 'Bulbasaur startup check';
    await store.setDexData(catalogOf(updated));
    await store.markCurrentRevision();
    await Hive.close();

    await store.open(useStartupPage: true);
    expect(store.startupPage, isNull);
    expect(store.getDexData().species[1]!.name, 'Bulbasaur startup check');
  });

  test(
    'restores Area order, groups, counts, chapters, and mode filtering',
    () async {
      final payload = areaNavigationPayload();
      payload['acquisitions'].add({
        'id': 'nav:hardcore-only',
        'kind': 'pokemon',
        'method': 'gift',
        'areaIds': ['6-5'],
        'speciesId': 2,
        'level': 5,
        'availability': [
          {
            'requirements': [
              {'kind': 'setting', 'setting': 'hardcore', 'enabled': true},
            ],
          },
        ],
      });
      final full = catalogOf(payload);
      await prepare(full, DexCategories.areas);
      await Hive.openBox<String>(Settings.boxName, path: directory.path);
      for (final (hardcore, minimal) in [
        (false, false),
        (false, true),
        (true, false),
        (true, true),
      ]) {
        await Settings.setFlag(SettingKey.hardcore, hardcore);
        await Settings.setFlag(SettingKey.minimalGrinding, minimal);
        await store.open(useStartupPage: true);
        expect(store.tryGetDexData(), isNull);
        expect(store.startupPage!.data, isNull);
        final restored = store.startupPage!.areas!;
        final catalog = AreaCatalog.fromData(
          full,
          mode: GameMode.of(hardcore: hardcore, minimalGrinding: minimal),
        );
        expect(restored.mode, catalog.mode);
        expect(
          restored.caps.map(
            (cap) => (cap.id, cap.name, cap.normalCap, cap.hardcoreCap),
          ),
          full.caps.map(
            (cap) => (cap.id, cap.name, cap.normalCap, cap.hardcoreCap),
          ),
        );
        expect(
          restored.entries.map((entry) => entry.id == '6-5').contains(true),
          hardcore,
        );
        expect(
          restored.entries.map(
            (row) => [
              row.id,
              row.index,
              row.name,
              row.pokemonCount,
              row.chapter?.toJson(),
            ],
          ),
          catalog.destinations.map(
            (row) => [
              row.id,
              row.index,
              row.name,
              row.pokemonCount,
              catalog.chapterFor(row)?.toJson(),
            ],
          ),
        );
        for (final query in [' B1F ', 'Mt. Moon B1F', ' Silph ', 'missing']) {
          expect(
            restored.search(query).map((row) => row.id),
            catalog.searchDestinations(query).map((row) => row.id),
          );
        }
      }
    },
  );

  testWidgets(
    'opens an Area from the cached list before the catalog is ready',
    (tester) async {
      final full = areaNavigationFixture();
      await tester.runAsync(() async {
        await prepare(full, DexCategories.areas);
        await store.open(useStartupPage: true);
      });
      final finished = Completer<DexData>();
      final api = _StagedApi(() => finished.future);
      Api.override = api;
      addTearDown(() => Api.override = null);
      final router = AppRouter().router;
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(routerConfig: router, theme: CustomThemeData.data),
      );
      await tester.pump(const Duration(milliseconds: 1));
      final moon = find.text('Mt. Moon');
      expect(moon, findsOneWidget);
      expect(find.text('3 Pokémon · 1F / B1F'), findsOneWidget);
      expect(api.calls, 1);
      expect(store.tryGetDexData(), isNull);
      await tester.tap(moon);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(AreaPage), findsNothing);
      await tester.runAsync(() async {
        await store.ensureCatalogLoaded();
        finished.complete(store.getDexData());
      });
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(AreaPage), findsOneWidget);
      expect(find.text('B1F'), findsOneWidget);
      await tester.tap(find.text('B1F'));
      await tester.pumpAndSettle();
      expect(find.text(full.species[2]!.name), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Mt. Moon'), findsOneWidget);
      expect(find.text('3 Pokémon · 1F / B1F'), findsOneWidget);
    },
  );

  for (final (page, tile) in [
    (DexCategories.pokedex, PokemonTile),
    (DexCategories.trainers, AreaTrainerTile),
  ]) {
    testWidgets(
      'renders $page then shares the pending full catalog on navigation',
      (tester) async {
        final full = trainerDexFixture();
        await tester.runAsync(() async {
          await prepare(full, page);
          await store.open(useStartupPage: true);
          // Scroll callbacks write settings without awaiting disk I/O in a frame.
          final settings = Hive.box<String>(Settings.boxName);
          final stored = settings.toMap();
          await settings.close();
          final memorySettings = await Hive.openBox<String>(
            Settings.boxName,
            bytes: Uint8List(0),
          );
          await memorySettings.putAll(stored);
        });
        final started = Completer<void>();
        final finished = Completer<DexData>();
        final api = _StagedApi(() {
          expect(tester.any(find.byType(tile)), isTrue);
          started.complete();
          return finished.future;
        });
        Api.override = api;
        addTearDown(() => Api.override = null);
        await tester.pumpWidget(
          MaterialApp(theme: CustomThemeData.data, home: const Home()),
        );
        await tester.pump(const Duration(milliseconds: 1));
        expect(started.isCompleted, isTrue);
        expect(find.byType(tile), findsWidgets);
        expect(store.tryGetDexData(), isNull);
        final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold));
        scaffold.openDrawer();
        await tester.pump(const Duration(milliseconds: 300));
        tester
            .widget<CustomDrawer>(find.byType(CustomDrawer))
            .onCategorySelected(DexCategories.natures);
        scaffold.closeDrawer();
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        await tester.runAsync(() async {
          await Hive.box<String>(Settings.boxName).close();
          await Hive.openBox<String>(Settings.boxName, path: directory.path);
          await store.ensureCatalogLoaded();
          finished.complete(store.getDexData());
        });
        await tester.pumpAndSettle();
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(api.calls, 1);
      },
    );
  }
}

class _StagedApi implements Api {
  _StagedApi(this.load);
  final Future<DexData> Function() load;
  int calls = 0;

  @override
  final store = CatalogStore();

  @override
  Future<DexData> getDataDex({bool noCache = false}) {
    calls++;
    return load();
  }

  @override
  Future<CatalogUpdate> checkForUpdate() async => CatalogUpdate.upToDate;
}
