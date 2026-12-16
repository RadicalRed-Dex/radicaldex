import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/sprite_pack.dart';
import 'package:radicaldex/services/startup_trace.dart';
import 'package:radicaldex/services/catalog_importer.dart';

typedef _CatalogLocation = ({String directory, String name});

/// Reads the cached catalog from [directory] in a background isolate.
///
/// Returns `null` when there is no cache file. A damaged file is renamed with
/// an `.invalid-` suffix instead of being deleted, and `null` is returned.
Future<DexData?> loadCachedCatalog(String directory, String name) async {
  final location = (directory: directory, name: name);
  if (!StartupTrace.isRecording) {
    return compute(_load, location, debugLabel: 'Read Radical Dex cache');
  }
  final result = await StartupTrace.measureAsync(
    'cache.isolate_round_trip',
    () =>
        compute(_measuredLoad, location, debugLabel: 'Read Radical Dex cache'),
  );
  StartupTrace.addWorkerPhases('cache_worker', result.phases);
  return result.value;
}

Future<StartupWorkerResult<DexData?>> _measuredLoad(
  _CatalogLocation location,
) => StartupTrace.worker('cache.worker_total', () => _load(location));

/// Writes the data.json [json] and sprites.bin [sprites] bytes to the cache
/// files of [directory] in a background isolate.
///
/// The sprite pack is named by its SHA-256, so catalog.json always names the
/// pack it was written with. The pack is written first, then catalog.json, and
/// each file is written next to its destination, then renamed: an interrupted
/// write never leaves a partial cache. The packs of older catalogs are then
/// deleted.
Future<void> saveCachedCatalog(
  String directory,
  String name,
  Uint8List json,
  Uint8List sprites,
) => compute(_save, (
  location: (directory: directory, name: name),
  json: json,
  sprites: sprites,
), debugLabel: 'Write Radical Dex cache');

/// Reads the catalog file at [path] and the sprite pack it names.
///
/// Throws a [FormatException] when the catalog is invalid or its pack is
/// missing.
Future<DexData> readCatalogFile(String path) async {
  final file = File(path);
  final json = CatalogImporter.decodeJson(
    await StartupTrace.measureAsync('cache.file_read', file.readAsBytes),
  );
  final pack = File(spritePackPath(path, json));
  if (!await pack.exists()) {
    throw const FormatException('The sprite pack of the catalog is missing.');
  }
  final sprites = await StartupTrace.measureAsync(
    'cache.sprites_read',
    pack.readAsBytes,
  );
  return CatalogImporter.read(json, SpritePack(sprites));
}

/// Path of the sprite pack named by the catalog [json] stored at
/// [catalogPath].
String spritePackPath(String catalogPath, JsonMap json) {
  final digest = json['assets']?['spritePack']?['sha256'];
  if (digest is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
    throw const FormatException('Invalid sprite pack digest.');
  }
  final file = File(catalogPath);
  final name = file.uri.pathSegments.last.replaceFirst(RegExp(r'\.json$'), '');
  return '${file.parent.path}${Platform.pathSeparator}$name.$digest.sprites';
}

File _catalogFile(_CatalogLocation location) =>
    File('${location.directory}${Platform.pathSeparator}${location.name}.json');

Future<DexData?> _load(_CatalogLocation location) async {
  final file = _catalogFile(location);
  if (!await file.exists()) return null;
  try {
    return await readCatalogFile(file.path);
  } catch (error) {
    if (!_isInvalidCatalog(error)) rethrow;
    await _preserveInvalidFile(file);
    return null;
  }
}

bool _isInvalidCatalog(Object error) =>
    error is FormatException || error is TypeError || error is RangeError;

/// Renames a damaged [file] with an `.invalid-<time>` suffix, keeping only the
/// most recent damaged copy: each one is as large as the catalog.
Future<void> _preserveInvalidFile(File file) async {
  final prefix = '${file.uri.pathSegments.last}.invalid-';
  await for (final entry in file.parent.list()) {
    if (entry is File && entry.uri.pathSegments.last.startsWith(prefix)) {
      await entry.delete();
    }
  }
  await file.rename(
    '${file.path}.invalid-${DateTime.now().microsecondsSinceEpoch}',
  );
}

Future<void> _save(
  ({_CatalogLocation location, Uint8List json, Uint8List sprites}) request,
) async {
  final file = _catalogFile(request.location);
  final pack = File(
    spritePackPath(file.path, CatalogImporter.decodeJson(request.json)),
  );
  if (!await pack.exists()) await _writeFile(pack, request.sprites);
  await _writeFile(file, request.json);
  final prefix = '${request.location.name}.';
  await for (final entry in file.parent.list()) {
    final name = entry.uri.pathSegments.last;
    if (entry is File &&
        entry.path != pack.path &&
        name.startsWith(prefix) &&
        name.endsWith('.sprites')) {
      await entry.delete();
    }
  }
}

Future<void> _writeFile(File file, Uint8List bytes) async {
  // A process stopped during a write can leave a pending file. The reader uses
  // the live file only after the completed write is renamed into place.
  final pending = File('${file.path}.pending');
  await pending.writeAsBytes(bytes, flush: true);
  await pending.rename(file.path);
}
