import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/services/catalog_store.dart';

import 'support/fixture.dart';

import 'package:radicaldex/services/settings.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final store = CatalogStore();
  late Directory root, documents, support;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('radicaldex_folders_');
    documents = Directory('${root.path}/documents')..createSync();
    support = Directory('${root.path}/support');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(pathChannel, (
      call,
    ) async {
      return call.method == 'getApplicationSupportDirectory'
          ? support.path
          : documents.path;
    });
  });

  tearDown(() async {
    await Hive.close();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(pathChannel, null);
    await root.delete(recursive: true);
  });

  test('the catalog is saved in Application Support, settings stay in '
      'Documents', () async {
    await store.open();
    await store.setDexData(sourceFixture());
    await pumpEventQueue();

    expect(File('${support.path}/catalog.json').existsSync(), isTrue);
    expect(
      documents.listSync().map((e) => e.uri.pathSegments.last),
      isNot(contains(startsWith('catalog'))),
    );
    expect(
      File('${documents.path}/${Settings.boxName.toLowerCase()}.hive')
          .existsSync(),
      isTrue,
    );
  });
}
