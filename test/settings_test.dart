import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/dex_caps.dart';
import 'package:radicaldex/screens/pokemon/pokemon_info_page.dart';
import 'package:radicaldex/screens/settings_page.dart';

import 'support/ability_fixture.dart';

import 'package:radicaldex/services/asset_licenses.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:flutter/foundation.dart' show LicenseRegistry;
import 'package:radicaldex/models/display_options.dart';

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_settings_');
    Hive.init(directory.path);
    await Hive.openBox<String>(Settings.boxName);
  });
  setUp(() => Hive.box<String>(Settings.boxName).clear());
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> toggleHardcore(WidgetTester tester) async {
    // The switch callback starts a Hive write. Create and flush that work
    // outside fake async, so Hive.close can finish after the widget test.
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('hardcore-setting')));
      await Hive.box<String>(Settings.boxName).flush();
    });
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Hardcore switch uses the existing global preference and persists',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
      expect(Settings.flag(SettingKey.hardcore), isFalse);
      expect(find.text('Default mode'), findsOneWidget);
      await toggleHardcore(tester);
      expect(Settings.flag(SettingKey.hardcore), isTrue);
      expect(Settings.read(SettingKey.hardcore), '1');
      expect(find.text('Hardcore mode'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('hardcore-setting')),
            )
            .value,
        isTrue,
      );
      await toggleHardcore(tester);
      expect(Settings.flag(SettingKey.hardcore), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  test('bundled font and icon licenses are registered', () async {
    AssetLicenses.register();
    AssetLicenses.register();
    final packages = <String>[];
    await for (final entry in LicenseRegistry.licenses) {
      packages.addAll(entry.packages);
    }
    expect(packages.where((p) => p == 'Nunito'), hasLength(1));
    expect(packages, contains('Material Symbols'));
    expect(packages, contains('Type symbols (AdeptCharon)'));
  });

  testWidgets('Settings opens the licenses page', (tester) async {
    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(
          path: '/settings',
          builder: (_, _) => const SettingsPage(),
          routes: [
            GoRoute(
              path: 'licenses',
              builder: (_, _) => const AppLicensePage(),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: CustomThemeData.data, routerConfig: router),
    );
    final tile = find.byKey(const ValueKey('licenses-setting'));
    await tester.scrollUntilVisible(tile, 200);
    await tester.tap(tile);
    // The page keeps a spinner while it reads the licenses, so it never
    // settles in a widget test: pump through the route transition only.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LicensePage), findsOneWidget);
    // Light text on the dark background of the page.
    final theme = Theme.of(tester.element(find.byType(LicensePage)));
    expect(theme.textTheme.bodyMedium!.color, CustomThemeData.whiteColor);
    expect(theme.scaffoldBackgroundColor, CustomThemeData.blackColor);
    expect(tester.takeException(), isNull);
  });

  test('crash reports are off until the user turns them on', () async {
    expect(Settings.crashReportsEnabled, isFalse);
    await Settings.setFlag(SettingKey.crashReports, true);
    expect(Settings.crashReportsEnabled, isTrue);
    await Settings.setFlag(SettingKey.crashReports, false);
    expect(Settings.crashReportsEnabled, isFalse);
  });

  testWidgets('Minimal Grinding is saved and forced on by Hardcore', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    final setting = find.byKey(const ValueKey('minimal-grinding-setting'));
    SwitchListTile tile() => tester.widget<SwitchListTile>(setting);
    expect(tile().value, isFalse);
    await tester.runAsync(() async {
      await tester.tap(setting);
      await Hive.box<String>(Settings.boxName).flush();
    });
    await tester.pumpAndSettle();
    expect(Settings.flag(SettingKey.minimalGrinding), isTrue);
    expect(Settings.read(SettingKey.minimalGrinding), '1');
    await tester.runAsync(() async {
      await tester.tap(setting);
      await Hive.box<String>(Settings.boxName).flush();
    });
    await tester.pumpAndSettle();
    expect(Settings.flag(SettingKey.minimalGrinding), isFalse);

    await toggleHardcore(tester);
    expect(tile().value, isTrue);
    expect(tile().onChanged, isNull);
    expect(find.text('Always on in Hardcore mode'), findsOneWidget);
    expect(Settings.flag(SettingKey.minimalGrinding), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trainer layout is selected and saved from Settings', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    expect(Settings.trainerPageLayout, TrainerPageLayout.compact);
    final setting = find.byKey(const ValueKey('trainer-layout-setting'));
    final list = find.descendant(of: setting, matching: find.text('List'));
    await tester.scrollUntilVisible(setting, 100);
    await tester.ensureVisible(list);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(list);
      await Hive.box<String>(Settings.boxName).flush();
    });
    await tester.pumpAndSettle();
    expect(Settings.trainerPageLayout, TrainerPageLayout.list);
    expect(
      tester
          .widget<SegmentedButton<TrainerPageLayout>>(
            find.byType(SegmentedButton<TrainerPageLayout>),
          )
          .selected,
      {TrainerPageLayout.list},
    );
  });

  testWidgets(
    'an already mounted Pokemon sheet updates and restores stats after Settings',
    (tester) async {
      final data = abilityFixture();
      data.caps.add(
        DexCaps(id: 0, name: 'Brock', normalCap: 15, hardcoreCap: 25),
      );
      await tester.pumpWidget(
        MaterialApp(
          routes: {'/settings': (_) => const SettingsPage()},
          home: Builder(
            builder: (context) => Scaffold(
              appBar: AppBar(
                actions: [
                  IconButton(
                    tooltip: 'Settings',
                    icon: const Icon(Icons.settings),
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/settings'),
                  ),
                ],
              ),
              body: PokemonInfoPage(
                data: data,
                species: data.species[1]!,
                colors: const [
                  Colors.black,
                  Colors.black,
                  Colors.grey,
                  Colors.white,
                  Colors.white,
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Min'));
      await tester.tap(find.text('Min'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Level 15 Pokémon, Hindering nature, 0 IVs'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await toggleHardcore(tester);
      Navigator.of(tester.element(find.byType(SettingsPage))).pop();
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Level 25 Pokémon, Hindering nature, 31 IVs, 0 EVs',
        ),
        findsOneWidget,
      );
      expect(
        Settings.flag(SettingKey.minimalGrinding),
        isFalse,
        reason: 'Hardcore implies MGM for calculations without changing the separate preference.',
      );
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await toggleHardcore(tester);
      Navigator.of(tester.element(find.byType(SettingsPage))).pop();
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Level 15 Pokémon, Hindering nature, 0 IVs'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Max'));
      await tester.tap(find.text('Max'));
      await tester.pumpAndSettle();
      expect(find.textContaining('31 IVs, 252 EVs'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
