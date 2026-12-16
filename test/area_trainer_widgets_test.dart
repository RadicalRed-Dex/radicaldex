import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/screens/area_page.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/area_trainer_tile.dart';

import 'support/area_trainer_fixture.dart';
import 'support/bugsy_fixture.dart';
import 'support/trainer_audit_fixture.dart';

import 'package:radicaldex/services/settings.dart';

import 'support/catalog_builder.dart';

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp(
      'radicaldex_area_trainers_',
    );
    Hive.init(directory.path);
    await Hive.openBox<String>(Settings.boxName);
  });
  setUp(() => Hive.box<String>(Settings.boxName).clear());
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester,
    Widget child, {
    double width = 400,
    double scale = 1,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: child,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  AreaTrainerBattle classic(DexData data) =>
      AreaTrainerCatalog(data)
          .groupsForArea(data.areas.first, mode: GameMode.normal)
          .last
          .battles
          .first;

  testWidgets('gender characters use the bundled monochrome font', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final bytes = await rootBundle.load('fonts/RadicalDexSymbols.ttf');
      expect(bytes.lengthInBytes, greaterThan(1000));
      final loader = FontLoader('RadicalDexSymbols')
        ..addFont(Future.value(bytes));
      await loader.load();
    });
    final payload = areaTrainerPayload();
    payload['trainers']['8001']['displayName'] = 'Swimmer♂ Luis';
    final data = catalogOf(payload);
    await mount(
      tester,
      Scaffold(
        body: AreaTrainerTile(data: data, battle: classic(data)),
      ),
    );
    final text = tester.widget<Text>(find.text('Swimmer♂\uFE0E Luis'));
    expect(text.style?.fontFamilyFallback, contains('RadicalDexSymbols'));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unconditional trainers appear before the separate item-condition section',
    (tester) async {
      final payload = areaTrainerPayload();
      payload['battles'][0]['availability'][0]['requirements'] =
          <Map<String, dynamic>>[];
      final data = catalogOf(payload);
      await mount(tester, AreaPage(data: data, areaIndex: 0));
      await tester.tap(find.text('Trainers'));
      await tester.pumpAndSettle();
      expect(find.text('If you have ${data.items[1]!.name}'), findsOneWidget);
      expect(find.text('Other trainers'), findsNothing);
      expect(
        tester.getTopLeft(find.byType(AreaTrainerTile).first).dy,
        lessThan(
          tester.getTopLeft(find.text('If you have ${data.items[1]!.name}')).dy,
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the actual gambling activity shows one card with all three wagers',
    (tester) async {
      final data = trainerAuditFixture();
      final area = data.areas.singleWhere((a) => a.id == '10-14');
      final battle = AreaTrainerCatalog(data)
          .groupsForArea(area, mode: GameMode.normal)
          .single
          .battles
          .single;
      await mount(
        tester,
        Scaffold(
          body: AreaTrainerTile(data: data, battle: battle),
        ),
      );
      expect(
        find.textContaining(
          'Metronome only · Bet \$10,000 / \$50,000 / \$100,000',
        ),
        findsOneWidget,
      );
      expect(find.byType(AreaTrainerTile), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'actual Bugsy cards change both ways after the shared Hardcore setting changes',
    (tester) async {
      final data = bugsyFixture();
      final index = data.areas.indexWhere((a) => a.id == '3-44');
      await mount(tester, AreaPage(data: data, areaIndex: index));
      await tester.tap(find.text('Trainers'));
      await tester.pumpAndSettle();
      AreaTrainerTile card(int id) => tester
          .widgetList<AreaTrainerTile>(find.byType(AreaTrainerTile))
          .singleWhere((c) => c.battle.trainers.first.id == id);
      expect(card(47).battle.trainers.single.pokemon, hasLength(4));
      expect(
        find.text('Battle effects: Rain (area weather)'),
        findsNWidgets(2),
      );
      await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
      await tester.pumpAndSettle();
      expect(card(47).battle.trainers.single.pokemon, hasLength(6));
      expect(
        card(8).battle.trainers.single.pokemon
            .every((p) => p.level['kind'] == 'playerPartyMaximum'),
        isTrue,
      );
      expect(
        find.text('Battle effects: Rain (area weather)'),
        findsNWidgets(2),
      );
      await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, false));
      await tester.pumpAndSettle();
      expect(card(47).battle.trainers.single.pokemon, hasLength(4));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'an open Area rebinds its catalogs after the catalog is replaced',
    (tester) async {
      try {
        final previous = bugsyFixture(rain: false);
        CatalogStore().useMemoryCatalog(previous);
        final index = previous.areas.indexWhere((a) => a.id == '3-44');
        await mount(tester, AreaPage(areaIndex: index));
        await tester.tap(find.text('Trainers'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Battle effects: Rain'), findsNothing);
        final state = tester.state(find.byType(AreaPage));
        CatalogStore().useMemoryCatalog(bugsyFixture());
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(AreaPage)), same(state));
        expect(
          find.text('Battle effects: Rain (area weather)'),
          findsNWidgets(2),
        );
        await tester.runAsync(
          () => Settings.setFlag(SettingKey.hardcore, true),
        );
        await tester.pumpAndSettle();
        final bugsy = tester
            .widgetList<AreaTrainerTile>(find.byType(AreaTrainerTile))
            .singleWhere((c) => c.battle.trainers.first.id == 47);
        expect(bugsy.battle.trainers.single.pokemon, hasLength(6));
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        CatalogStore().useMemoryCatalog();
      }
    },
  );

  testWidgets(
    'an injected replacement dataset also refreshes an existing Area state',
    (tester) async {
      final previous = bugsyFixture(rain: false);
      final index = previous.areas.indexWhere((a) => a.id == '3-44');
      final current = ValueNotifier(previous);
      addTearDown(current.dispose);
      await mount(
        tester,
        ValueListenableBuilder<DexData>(
          valueListenable: current,
          builder: (_, data, _) => AreaPage(data: data, areaIndex: index),
        ),
      );
      await tester.tap(find.text('Trainers'));
      await tester.pumpAndSettle();
      final state = tester.state(find.byType(AreaPage));
      current.value = bugsyFixture();
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(AreaPage)), same(state));
      expect(
        find.text('Battle effects: Rain (area weather)'),
        findsNWidgets(2),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'classic card shows portrait then six left-aligned sprite/level pairs',
    (tester) async {
      final data = areaTrainerFixture();
      await mount(
        tester,
        Scaffold(
          body: AreaTrainerTile(data: data, battle: classic(data)),
        ),
      );
      expect(find.text('Ace Trainer Alice'), findsOneWidget);
      expect(find.text('Lv. 42'), findsOneWidget);
      expect(find.text('Lv. -1'), findsOneWidget);
      expect(find.text('Lv.'), findsOneWidget);
      expect(find.text('Lv. 250'), findsOneWidget);
      expect(find.text('Lv. ?'), findsNWidgets(2));
      final portrait = find.byWidgetPredicate(
        (w) => w is Image && w.width == 56,
      );
      expect(portrait, findsOneWidget);
      expect(
        tester.getTopLeft(portrait).dx,
        lessThan(tester.getTopLeft(find.text('Ace Trainer Alice')).dx),
      );
      expect(
        tester.getCenter(find.text('Lv. 42')).dx,
        lessThan(tester.getCenter(find.text('Lv. -1')).dx),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'double opponents and partner share one card with labelled separators',
    (tester) async {
      final data = areaTrainerFixture();
      final battle = AreaTrainerCatalog(data)
          .groupsForArea(data.areas.first, mode: GameMode.normal)
          .first
          .battles
          .single;
      await mount(
        tester,
        Scaffold(
          body: AreaTrainerTile(data: data, battle: battle),
        ),
      );
      expect(find.byType(AreaTrainerTile), findsOneWidget);
      expect(find.text('Alice'), findsNothing);
      expect(find.text('Ace Trainer Alice'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('Brendan'), findsOneWidget);
      expect(find.text('Double Battle'), findsOneWidget);
      expect(find.text('Partner'), findsOneWidget);
      expect(find.text('Double Battle · Partner'), findsNothing);
      expect(find.byType(Divider), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a single-trainer 2v2 appears only in the effects footer', (
    tester,
  ) async {
    final payload = areaTrainerPayload();
    payload['battles'] = [payload['battles'][0]];
    payload['battles'][0]['availability'][0]['format'] = 'double';
    final data = catalogOf(payload);
    final battle = classic(data);
    expect(battle.isSingleTrainerDouble, isTrue);
    await mount(
      tester,
      Scaffold(
        body: AreaTrainerTile(data: data, battle: battle),
      ),
    );
    expect(find.text('Double Battle'), findsNothing);
    expect(find.text('Battle effects: Double Battle'), findsOneWidget);
    expect(find.byType(Divider), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a held matching Mega Stone displays its Mega sprite and accessible name',
    (tester) async {
      final payload = areaTrainerPayload();
      payload['trainers']['8001']['teams'][0]['pokemon'] = [
        {
          ...previewPokemon(3, {'kind': 'fixed', 'value': 42}),
          'heldItemId': 533,
        },
      ];
      final data = catalogOf(payload);
      await mount(
        tester,
        Scaffold(
          body: AreaTrainerTile(data: data, battle: classic(data)),
        ),
      );
      final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
      expect(tooltip.message, contains('Venusaur-Mega'));
      expect(find.text('Lv. 42'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Area uses native condition groups and reacts to mode changes', (
    tester,
  ) async {
    final data = areaTrainerFixture();
    await mount(tester, AreaPage(data: data, areaIndex: 0));
    expect(find.text('If you have ${data.items[1]!.name}'), findsOneWidget);
    expect(find.text('After Brock'), findsOneWidget);
    expect(find.byType(AreaTrainerTile), findsNWidgets(2));
    await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
    await tester.pumpAndSettle();
    expect(find.text('Lv. 42'), findsNothing);
    expect(find.text('Lv. 44'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'team reserves six equal-width cells with transparent empty slots',
    (tester) async {
      final data = areaTrainerFixture();
      final catalog = AreaTrainerCatalog(data);
      final battle = catalog
          .groupsForArea(data.areas.first, mode: GameMode.hardcore)
          .last
          .battles
          .first;
      await mount(
        tester,
        Scaffold(
          body: AreaTrainerTile(data: data, battle: battle),
        ),
      );
      final slots = [
        for (var i = 0; i < 6; i++)
          find.byKey(ValueKey(('area-trainer-slot', 8001, i))),
      ];
      for (final slot in slots) {
        expect(slot, findsOneWidget);
      }
      final widths = slots.map((slot) => tester.getSize(slot).width).toList();
      for (final width in widths) {
        expect(width, closeTo(widths.first, 0.01));
      }
      expect(find.byType(Tooltip), findsOneWidget);
      final portrait = find.byWidgetPredicate(
        (w) => w is Image && w.width == 56,
      );
      final preview = find.byKey(
        const ValueKey(('area-trainer-preview', 8001, false, 0)),
      );
      final row = find
          .descendant(of: preview, matching: find.byType(Row))
          .first;
      final content = find
          .descendant(of: row, matching: find.byType(Column))
          .first;
      expect(
        tester.getCenter(portrait).dy,
        closeTo(tester.getCenter(content).dy, 1),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'linked battles share a card and known effects appear below all teams',
    (tester) async {
      final payload = areaTrainerPayload();
      payload['battles'][1]['nextBattleId'] = 'preview:single';
      payload['battles'][0]['availability'][0]['requirements'] =
          payload['battles'][1]['availability'][0]['requirements'];
      payload['battles'][0]['availability'][0]['rules'] = [
        {
          'kind': 'playerPartyStatus',
          'partySlot': 0,
          'status': 'frostbite',
          'checkImmunities': true,
        },
      ];
      final data = catalogOf(payload);
      final battle = AreaTrainerCatalog(data)
          .groupsForArea(data.areas.first, mode: GameMode.normal)
          .single
          .battles
          .single;
      await mount(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: AreaTrainerTile(data: data, battle: battle),
          ),
        ),
      );
      expect(find.text('Back to Back'), findsOneWidget);
      final effects = find.byKey(const ValueKey('area-battle-effects'));
      expect(effects, findsOneWidget);
      expect(find.textContaining('frostbitten'), findsOneWidget);
      expect(
        tester.getTopLeft(effects).dy,
        greaterThan(tester.getTopLeft(find.text('Ace Trainer Alice').last).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Oak Back to Back remains visible after the three starter alternatives',
    (tester) async {
      final data = catalogOf(areaTrainerStoryPayload());
      await mount(tester, AreaPage(data: data, areaIndex: 0));
      final separator = find.text('Back to Back');
      await tester.scrollUntilVisible(
        separator,
        150,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 20,
      );
      await tester.pumpAndSettle();
      expect(separator, findsOneWidget);
      final cards = tester.widgetList<AreaTrainerTile>(
        find.byType(AreaTrainerTile),
      );
      final oak = cards.singleWhere(
        (card) => card.battle.trainers.first.id == 8001,
      );
      expect(oak.battle.sequence, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 400.0, 600.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('six-member team fits width $width with text scale $scale', (
        tester,
      ) async {
        final data = areaTrainerFixture();
        await mount(
          tester,
          Scaffold(
            body: SingleChildScrollView(
              child: AreaTrainerTile(data: data, battle: classic(data)),
            ),
          ),
          width: width,
          scale: scale,
        );
        expect(find.byType(Tooltip), findsNWidgets(6));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
