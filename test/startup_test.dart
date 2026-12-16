import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/main.dart' show StartupApp;
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/screens/home.dart';
import 'package:radicaldex/screens/categories/pokedex.dart';
import 'package:radicaldex/services/api.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/widgets/custom_drawer.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/models/display_options.dart';

import 'support/catalog_builder.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory directory;
  final store = CatalogStore();
  File directCache() =>
      File('${directory.path}${Platform.pathSeparator}catalog.json');

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_startup_');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      pathChannel,
      (_) async => directory.path,
    );
    Hive.init(directory.path);
  });

  tearDown(() async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(pathChannel, null);
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test(
    'an unreadable cache file is set aside and the catalog can be refreshed',
    () async {
      await store.open();
      await CaughtPokemon().setCaught(25, true);
      await Settings.setFlag(SettingKey.hardcore, true);
      await store.markCurrentRevision();
      await Hive.close();
      for (var attempt = 0; attempt < 2; attempt++) {
        await directCache().writeAsBytes([0xff, 0xfe]);
        await store.open();
        await Hive.close();
      }

      await store.open();
      expect(store.tryGetDexData(), isNull);
      expect(store.hasCurrentCatalog, isFalse);
      expect(CaughtPokemon().isCaught(25), isTrue);
      expect(Settings.flag(SettingKey.hardcore), isTrue);
      // Only the most recent damaged copy is kept.
      expect(
        directory.listSync().where(
          (file) => file.path.contains('catalog.json.invalid-'),
        ),
        hasLength(1),
      );
      await store.setDexData(sourceFixture());
      await store.markCurrentRevision();
      await Hive.close();
      await store.open();
      expect(store.getDexData().source.isPartial, isFalse);
      expect(store.hasCurrentCatalog, isTrue);
    },
  );

  test(
    'a partial write is ignored and a successful update replaces the live file',
    () async {
      final first = sourceFixture();
      final refresh = sourcePayload();
      refresh['items']['737']['name'] = 'Drednawite';
      final updated = catalogOf(refresh);
      final bytes = catalogFiles(refresh).json;
      await store.open();
      await store.setDexData(first);
      await Hive.close();

      final pending = File('${directCache().path}.pending');
      await pending.writeAsString('{');
      await store.open();
      expect(store.getDexData().source.json, first.source.json);
      await store.setDexData(updated, bytes: bytes);
      expect(await pending.exists(), isFalse);
      // The downloaded bytes are stored as they are, without encoding again.
      expect(await directCache().readAsBytes(), bytes);
      await Hive.close();

      await store.open();
      expect(store.getDexData().source.json, updated.source.json);
    },
  );

  test('obsolete category and sort settings have startup defaults', () async {
    await store.open();
    await Hive.box<String>(Settings.boxName).putAll({
      'lastCategory': 'removedCategory',
      'pokedexSortTypeMode': 'removedSortType',
      'pokedexSortOrderMode': 'removedSortOrder',
      'levelcap': 'invalid',
    });
    expect(Settings.lastCategory, DexCategories.pokedex);
    expect(Settings.pokedexSortType, SortType.id);
    expect(Settings.pokedexSortOrder, SortOrder.ascending);
    expect(Settings.levelCap, 0);
  });

  testWidgets('local startup shows progress, then offers a retry on failure', (
    tester,
  ) async {
    final firstAttempt = Completer<void>();
    final secondAttempt = Completer<void>();
    var attempts = 0;
    await tester.pumpWidget(
      StartupApp(
        initialize: () {
          attempts++;
          return attempts == 1 ? firstAttempt.future : secondAttempt.future;
        },
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    firstAttempt.completeError(StateError('open failed'));
    await tester.pumpAndSettle();
    expect(find.text('Could not open local data.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(attempts, 2);
    secondAttempt.completeError(StateError('open failed again'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a timed out disk attempt stays single while retrying', (
    tester,
  ) async {
    final opening = Completer<void>();
    var attempts = 0;
    await tester.pumpWidget(
      StartupApp(
        initialize: () {
          attempts++;
          return opening.future;
        },
      ),
    );
    await tester.pump(const Duration(seconds: 21));
    await tester.pumpAndSettle();
    expect(find.text('Could not open local data.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(attempts, 1);
    opening.completeError(StateError('open failed'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the catalog can retry without losing the drawer', (
    tester,
  ) async {
    final fixture = sourceFixture();
    await tester.runAsync(() async {
      await store.open();
      await store.setDexData(fixture);
    });
    final api = _RetryApi(fixture);
    Api.override = api;
    addTearDown(() => Api.override = null);
    await tester.pumpWidget(
      MaterialApp(theme: CustomThemeData.data, home: const Home()),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Could not load the catalog. Check your connection.'),
      findsOneWidget,
    );
    final menu = find.byTooltip('Open navigation menu');
    expect(menu, findsOneWidget);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.byType(CustomDrawer), findsOneWidget);
    expect(
      find.byKey(const ValueKey('non-affiliation-notice')),
      findsOneWidget,
    );
    expect(find.textContaining('Not affiliated with Nintendo'), findsOneWidget);
    tester.state<ScaffoldState>(find.byType(Scaffold)).closeDrawer();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(api.attempts, 2);
    expect(find.text('Retry'), findsNothing);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the main Pokédex uses a short sprite fade', (tester) async {
    final data = sourceFixture();
    await tester.runAsync(store.open);
    Widget page({Set<int>? speciesIds}) => MaterialApp(
      theme: CustomThemeData.data,
      home: Scaffold(
        body: PokedexPage(
          search: null,
          data: data,
          speciesIds: speciesIds,
          sortOrder: SortOrder.ascending,
          sortType: SortType.id,
          filterType: -1,
        ),
      ),
    );
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    final sprites = find.byType(AnimatedImage);
    expect(sprites, findsWidgets);
    expect(
      tester
          .widgetList<AnimatedImage>(sprites)
          .map((sprite) => sprite.fadeDuration),
      everyElement(const Duration(milliseconds: 80)),
    );
    await tester.pumpWidget(page(speciesIds: data.species.keys.toSet()));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<AnimatedImage>(sprites)
          .map((sprite) => sprite.fadeDuration),
      everyElement(AnimatedImage.defaultFadeDuration),
    );
  });
}

class _RetryApi implements Api {
  _RetryApi(this.fixture);

  final DexData fixture;
  int attempts = 0;

  @override
  final store = CatalogStore();

  @override
  Future<DexData> getDataDex({bool noCache = false}) async {
    if (attempts++ == 0) throw Exception('Offline');
    return fixture;
  }

  @override
  Future<CatalogUpdate> checkForUpdate() async => CatalogUpdate.upToDate;
}
