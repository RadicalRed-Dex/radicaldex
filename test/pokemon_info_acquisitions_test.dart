import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/screens/pokemon/pokemon_info_page.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/custom_modal.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

import 'support/catalog_builder.dart';

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp(
      'radicaldex_pokemon_sources_',
    );
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
    CatalogStore().useMemoryCatalog();
  });
  setUp(() async {
    await Hive.box<bool>(CaughtPokemon.boxName).clear();
    await Hive.box<bool>(CaughtPokemon.shinyBoxName).clear();
    await Hive.box<String>(Settings.boxName).clear();
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> mount(WidgetTester tester, DexData data, int id) async {
    await tester.runAsync(() => CatalogStore().setDexData(data));
    await tester.binding.setSurfaceSize(const Size(600, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: CustomThemeData.data,
        home: Scaffold(
          body: PokemonInfoPage(
            data: data,
            species: data.species[id]!,
            colors: const [
              Colors.black,
              Colors.blueGrey,
              Colors.lightBlue,
              Colors.cyan,
              Colors.white,
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      180,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 100,
    );
    await Scrollable.ensureVisible(tester.element(target), alignment: .5);
    await tester.pumpAndSettle();
  }

  testWidgets('Items appear before Locations and open the shared item sheet', (
    tester,
  ) async {
    final data = sourceFixture();
    await mount(tester, data, 310);
    final item = find.byKey(const ValueKey(('pokemon-held-item', 197)));
    await reveal(tester, item);
    expect(find.text('Items'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Items')).dy,
      lessThan(tester.getTopLeft(find.text('Locations')).dy),
    );
    await tester.tap(item);
    await tester.pumpAndSettle();
    expect(find.byType(CustomModal), findsOneWidget);
    expect(find.text('IN-GAME TEXT'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Items in an open Pokemon page follow the Hardcore setting', (
    tester,
  ) async {
    final data = sourceFixture();
    await mount(tester, data, 478);
    await reveal(
      tester,
      find.byKey(const ValueKey(('pokemon-held-item', 703))),
    );
    expect(find.text('Items'), findsOneWidget);
    await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey(('pokemon-held-item', 703))),
      findsNothing,
    );
    expect(find.text('Items'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a Code-only Pokemon shows one code source and no false absence message',
    (tester) async {
      final p = sourcePayload();
      p['acquisitions'] = [
        {
          'id': 'code:deoxys',
          'kind': 'pokemon',
          'method': 'mysteryGift',
          'speciesId': 410,
          'areaIds': ['4-1', '4-0'],
          'code': 'Deoxys_Code',
          'level': 85,
          'availability': [
            {
              'requirements': [
                {
                  'kind': 'milestone',
                  'milestoneId': 'milestone:HallOfFame',
                  'completed': true,
                },
              ],
            },
          ],
        },
      ];
      await mount(tester, catalogOf(p), 410);
      await reveal(
        tester,
        find.byKey(const ValueKey(('pokemon-code', 'Deoxys_Code'))),
      );
      expect(find.text('Code'), findsOneWidget);
      expect(find.text('After entering the Hall of Fame'), findsOneWidget);
      expect(
        find.text('The Pokémon is not present in this game.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
