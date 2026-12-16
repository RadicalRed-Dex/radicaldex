import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/screens/pokemon/pokemon_info_page.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/widgets/area_pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

import 'support/forms_gifts_fixture.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp(
      'radicaldex_forms_gifts_',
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
    await tester.binding.setSurfaceSize(const Size(600, 1100));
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

  testWidgets(
    'fusion conditions have a return arrow and the matching partner',
    (tester) async {
      final data = formsGiftsFixture();
      await mount(tester, data, 699);
      await reveal(
        tester,
        find.byKey(const ValueKey(('evolution-method', 752))),
      );
      expect(find.text('DNA Splicers\n(with Zekrom)'), findsOneWidget);
      expect(find.text('DNA Splicers\n(with Reshiram)'), findsOneWidget);
      expect(
        find.byKey(const ValueKey(('evolution-return', 752))),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey(('evolution-return', 753))),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Hardcore removes Shedinja from an already open evolution chain',
    (tester) async {
      final data = formsGiftsFixture();
      await mount(tester, data, 301);
      await reveal(tester, find.text('Shedinja'));
      expect(find.text('Shedinja'), findsOneWidget);
      await tester.runAsync(() => Settings.setFlag(SettingKey.hardcore, true));
      await tester.pumpAndSettle();
      expect(find.text('Shedinja'), findsNothing);
      expect(find.text('Ninjask'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Ogerpon uses the existing Eevee branch rows', (tester) async {
    final data = formsGiftsFixture();
    await mount(tester, data, 1357);
    await reveal(
      tester,
      find.byKey(const ValueKey(('evolution-method', 1358))),
    );
    final first = tester.getCenter(
      find.byKey(const ValueKey(('evolution-method', 1358))),
    );
    final second = tester.getCenter(
      find.byKey(const ValueKey(('evolution-method', 1359))),
    );
    expect(first.dy, lessThan(second.dy));
    expect(
      find.byKey(const ValueKey(('evolution-return', 1358))),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a guaranteed shiny gift uses the shiny sprite without altering catch preferences',
    (tester) async {
      final data = formsGiftsFixture();
      final gift = AreaCatalog.fromData(data).entries
          .expand((e) => e.pokemon)
          .expand((g) => g.encounters)
          .singleWhere((e) => e.species.id == 1088 && e.guaranteedShiny);
      await tester.pumpWidget(
        MaterialApp(
          theme: CustomThemeData.data,
          home: Scaffold(
            body: AreaPokemonTile(data: data, encounter: gift),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedImage>(find.byType(AnimatedImage)).spriteData,
        orderedEquals(data.sprites['1088']!.shiny),
      );
      expect(CaughtPokemon().isShiny(1088), isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
