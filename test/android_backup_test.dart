import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Android backup keeps the settings and caught Pokémon, never the
/// catalog files of Application Support (the Android files folder).
void main() {
  const res = 'android/app/src/main/res/xml';
  const excludeFiles = '<exclude domain="file" path="." />';

  test('the manifest enables the backup with the catalog rules', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:allowBackup="true"'));
    expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
  });

  test('every backup rule excludes the catalog folder', () {
    final legacy = File('$res/backup_rules.xml').readAsStringSync();
    expect(excludeFiles.allMatches(legacy), hasLength(1));
    final current = File('$res/data_extraction_rules.xml').readAsStringSync();
    expect(excludeFiles.allMatches(current), hasLength(2));
    expect(current, contains('<cloud-backup>'));
    expect(current, contains('<device-transfer>'));
  });
}
