import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/screens/settings_page.dart';
import 'package:radicaldex/services/imported_save.dart';
import 'package:radicaldex/services/save_file.dart';
import 'package:radicaldex/services/settings.dart';

import 'support/save_builder.dart';

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_save_');
    Hive.init(directory.path);
    await Hive.openBox<String>(Settings.boxName);
  });
  setUp(() => Hive.box<String>(Settings.boxName).clear());
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Uint8List hardcoreSave() {
    final builder = SaveBuilder()
      ..player('RED', trainerId: 12345, secretId: 54321);
    for (final flag in [
      SaveFlags.hardcore,
      SaveFlags.mgm,
      SaveFlags.learnsetRandomizer,
      SaveFlags.firstBadge,
    ]) {
      builder.setFlag(flag);
    }
    return builder.build();
  }

  /// Taps [finder], then waits until [done] holds. The import writes to
  /// Hive, so the wait runs outside fake async.
  Future<void> tapAndWait(
    WidgetTester tester,
    Finder finder,
    bool Function() done,
  ) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      for (var i = 0; i < 200 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Hive.box<String>(Settings.boxName).flush();
    });
    expect(done(), isTrue);
    await tester.pumpAndSettle();
  }

  testWidgets('importing a save shows it and applies its modes', (
    tester,
  ) async {
    final bytes = hardcoreSave();
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          pickSave: () async => (bytes: bytes, name: 'red.sav'),
        ),
      ),
    );
    expect(find.text('Import a save'), findsOneWidget);
    expect(Settings.flag(SettingKey.hardcore), isFalse);

    await tapAndWait(
      tester,
      find.byKey(const ValueKey('save-import-setting')),
      () => Settings.flag(SettingKey.minimalGrinding),
    );

    expect(find.text('RED'), findsOneWidget);
    expect(find.textContaining('ID 0xD4313039 · Badges: 1/8'), findsOneWidget);
    expect(find.textContaining('Hardcore · Minimal Grinding'), findsOneWidget);
    expect(find.textContaining('Randomizers: Learnsets'), findsOneWidget);
    expect(Settings.flag(SettingKey.hardcore), isTrue);
    expect(Settings.flag(SettingKey.minimalGrinding), isTrue);
    expect(ImportedSave.fileName, 'red.sav');
    expect(ImportedSave.load()?.trainerId, 12345);

    await tapAndWait(
      tester,
      find.byKey(const ValueKey('save-remove')),
      () => ImportedSave.fileName == null,
    );
    expect(find.text('Import a save'), findsOneWidget);
    expect(ImportedSave.load(), isNull);
    // Removing the save keeps the modes.
    expect(Settings.flag(SettingKey.hardcore), isTrue);
  });

  testWidgets('a wrong file shows an error and changes nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          pickSave: () async => (bytes: Uint8List(10), name: 'x.gba'),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('save-import-setting')));
    await tester.pumpAndSettle();
    expect(find.textContaining('not a Radical Red save'), findsOneWidget);
    expect(ImportedSave.load(), isNull);
    expect(Settings.flag(SettingKey.hardcore), isFalse);
  });

  testWidgets('cancelling the picker changes nothing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: SettingsPage(pickSave: () async => null)),
    );
    await tester.tap(find.byKey(const ValueKey('save-import-setting')));
    await tester.pumpAndSettle();
    expect(find.text('Import a save'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });
}
