import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/catalog_cache.dart';
import 'package:radicaldex/services/startup_page_cache.dart';

import 'support/area_navigation_fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test('area card metadata round trips and old files keep the other startup previews', () async {
    final dir = await Directory.systemTemp.createTemp(
      'radicaldex_area_layout_',
    );
    addTearDown(() => dir.delete(recursive: true));
    final catalog = File('${dir.path}/catalog.json');
    final payload = areaNavigationPayload();
    payload['acquisitions'].add({
      'id': 'nav:standalone-item',
      'kind': 'item',
      'method': 'gift',
      'areaIds': ['5-4'],
      'itemId': 1,
      'availability': [
        {'requirements': <dynamic>[]},
      ],
    });
    payload['trainerDex'] = {
      'entries': [
        {
          'areaId': '1-1',
          'trainerId': 8001,
          'stageId': 1,
          'classification': 'standard',
        },
      ],
    };
    final files = catalogFiles(payload);
    await saveCachedCatalog(dir.path, 'catalog', files.json, files.sprites);

    Future<StartupPageData?> read(StartupSection section) =>
        readStartupPage(catalog.path, 1, section, mode: GameMode.normal);

    expect(await prepareStartupPages(catalog.path, 1), isTrue);
    final first = (await read(StartupSection.areas))!.areas!;
    final moon = first.entries.singleWhere((entry) => entry.id == 'mt-moon');
    expect(moon.subAreaLabels, ['1F', 'B1F']);
    expect(moon.pokemonCount, 3);
    final center = first.entries.singleWhere((entry) => entry.id == '5-4');
    expect(center.contentLabels, contains('Items'));

    expect(await read(StartupSection.pokedex), isNotNull);
    final trainerPreview = (await read(StartupSection.trainers))!.trainers!;
    expect(trainerPreview.entries.single.areaId, '1-1');

    // A rebuild with this source would yield no trainers.
    final catalogWithoutTrainerOrder = catalogOf({
      ...payload,
      'trainerDex': {'entries': <dynamic>[]},
    });
    final fromCache = await prepareTrainerList(
      catalogWithoutTrainerOrder,
      path: catalog.path,
      revision: 1,
      mode: GameMode.normal,
    );
    expect(fromCache.entries.single.id, trainerPreview.entries.single.id);

    // A cache written in an earlier format is ignored.
    final sidecar = File('${catalog.path}.pages');
    final bytes = await sidecar.readAsBytes();
    final size = ByteData.sublistView(bytes).getUint32(0, Endian.little);
    final header = jsonDecode(utf8.decode(bytes.sublist(4, 4 + size))) as Map;
    header['format'] = 2;
    final oldHeader = utf8.encode(jsonEncode(header));
    final prefix = ByteData(4)..setUint32(0, oldHeader.length, Endian.little);
    await sidecar.writeAsBytes([
      ...prefix.buffer.asUint8List(),
      ...oldHeader,
      ...bytes.sublist(4 + size),
    ]);
    for (final section in StartupSection.values) {
      expect(await read(section), isNull);
    }
    expect(await prepareStartupPages(catalog.path, 1), isTrue);
    expect(
      (await read(StartupSection.areas))!.areas!.entries.any(
        (entry) => entry.id == 'mt-moon' && entry.subAreaLabels.length == 2,
      ),
      isTrue,
    );
  });

  test('without a page cache, the worker builds the trainer list from the catalog file', () async {
    final dir = await Directory.systemTemp.createTemp('radicaldex_trainers_');
    addTearDown(() => dir.delete(recursive: true));
    final catalog = File('${dir.path}/catalog.json');
    final payload = areaNavigationPayload();
    payload['trainerDex'] = {
      'entries': [
        {
          'areaId': '1-1',
          'trainerId': 8001,
          'stageId': 1,
          'classification': 'standard',
        },
      ],
    };
    final files = catalogFiles(payload);
    await saveCachedCatalog(dir.path, 'catalog', files.json, files.sprites);
    final data = catalogOf(payload);

    final fromFile = await prepareTrainerList(
      data,
      path: catalog.path,
      revision: 1,
      mode: GameMode.normal,
    );
    final inMemory = await prepareTrainerList(
      data,
      path: null,
      revision: 1,
      mode: GameMode.normal,
    );
    expect(fromFile.entries.single.areaId, '1-1');
    expect(
      fromFile.entries.map((entry) => entry.id),
      inMemory.entries.map((entry) => entry.id),
    );
  });
}
