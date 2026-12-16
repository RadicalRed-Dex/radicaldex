import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/catalog_cache.dart';
import 'package:radicaldex/services/catalog_importer.dart';

import 'support/catalog_builder.dart';
import 'support/fixture.dart';

void main() {
  /// The catalog files of the source fixture, with [change] applied to the
  /// decoded data.json.
  ({Uint8List json, Uint8List sprites}) files([
    void Function(JsonMap json, Uint8List sprites)? change,
  ]) {
    final files = catalogFiles(sourcePayload());
    if (change == null) return files;
    final json = CatalogImporter.decodeJson(files.json);
    final sprites = Uint8List.fromList(files.sprites);
    change(json, sprites);
    return (json: utf8.encode(jsonEncode(json)), sprites: sprites);
  }

  test('the sprites are views of the pack, without copies', () {
    final (:json, :sprites) = files();
    final data = CatalogImporter.readFiles(json, sprites);
    final sprite = data.sprites['1']!;
    expect(sprite.image.buffer, sprites.buffer);
    expect(sprite.image.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    final range = data.source.json['assets']['pokemon']['1'] as List;
    expect(sprite.image.offsetInBytes, range[0]);
    expect(sprite.image.length, range[1]);
  });

  test('a pack of another size is refused', () {
    final (:json, :sprites) = files();
    expect(
      () => CatalogImporter.readFiles(json, Uint8List(sprites.length + 1)),
      throwsFormatException,
    );
  });

  test('a file without the pack header is refused', () {
    final (:json, :sprites) = files((json, sprites) => sprites[0] = 0);
    expect(
      () => CatalogImporter.readFiles(json, sprites),
      throwsFormatException,
    );
  });

  test('a range out of the pack is refused', () {
    final broken = files((json, sprites) {
      json['assets']['pokemon']['1'] = [sprites.length - 10, 20];
    });
    expect(
      () => CatalogImporter.readFiles(broken.json, broken.sprites),
      throwsFormatException,
    );
  });

  test('an image that is not a PNG is refused', () {
    final broken = files((json, sprites) {
      final start = (json['assets']['pokemon']['1'] as List)[0] as int;
      sprites[start] = 0;
    });
    expect(
      () => CatalogImporter.readFiles(broken.json, broken.sprites),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('PNG'),
        ),
      ),
    );
  });

  test('an oversized image is refused', () {
    final broken = files((json, sprites) {
      final start = (json['assets']['pokemon']['1'] as List)[0] as int;
      ByteData.sublistView(sprites).setUint32(start + 16, 4096);
    });
    expect(
      () => CatalogImporter.readFiles(broken.json, broken.sprites),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('too large'),
        ),
      ),
    );
  });

  test('a cached catalog without its pack is set aside', () async {
    final directory = await Directory.systemTemp.createTemp('radicaldex_pack_');
    addTearDown(() => directory.delete(recursive: true));
    final (:json, :sprites) = files();
    await saveCachedCatalog(directory.path, 'catalog', json, sprites);
    expect(await loadCachedCatalog(directory.path, 'catalog'), isNotNull);

    final pack = directory
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.sprites'))
        .single;
    await pack.delete();
    expect(await loadCachedCatalog(directory.path, 'catalog'), isNull);
    expect(File('${directory.path}/catalog.json').existsSync(), isFalse);
  });
}
