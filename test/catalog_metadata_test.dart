import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/services/catalog_metadata.dart';

void main() {
  late Directory directory;
  late String path;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_meta_');
    path = '${directory.path}/catalog.meta.json';
  });
  tearDown(() => directory.delete(recursive: true));

  test('a missing or damaged record reads as no catalog', () async {
    expect((await CatalogMetadata.read(path)).revision, 0);
    await File(path).writeAsString('{"revision": "2", "signature": 3}');
    final damaged = await CatalogMetadata.read(path);
    expect(damaged.revision, 0);
    expect(damaged.signature, isNull);
    await File(path).writeAsString('not json');
    expect((await CatalogMetadata.read(path)).version, 0);
  });

  test('the record is written whole and read back', () async {
    await const CatalogMetadata(
      revision: 2,
      signature: 'sig',
      version: 7,
    ).copyWith(rejectedSignature: 'bad').write(path);
    final read = await CatalogMetadata.read(path);
    expect(
      (read.revision, read.signature, read.version, read.rejectedSignature),
      (2, 'sig', 7, 'bad'),
    );
    expect(File('$path.tmp').existsSync(), isFalse);
  });
}
