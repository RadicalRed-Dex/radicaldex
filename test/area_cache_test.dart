import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/services/api.dart';
import 'package:radicaldex/services/catalog_store.dart';

import 'support/area_fixture.dart';
import 'support/fixture.dart';
import 'support/catalog_builder.dart';
import 'support/signed_catalog.dart';

import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

void main() {
  late Directory directory;
  late String publicKey;
  setUpAll(() async {
    publicKey = await testPublicKey();
    directory = await Directory.systemTemp.createTemp('radicaldex_v4_cache_');
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
    CatalogStore().useMemoryCatalog();
  });
  setUp(() async {
    await Hive.box<String>(Settings.boxName).clear();
    await CatalogStore().clearCatalogMetadata();
    await CatalogStore().setDexData(areaFixture());
    await CaughtPokemon().setCaught(1, true);
    await Settings.setFlag(SettingKey.minimalGrinding, true);
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('the first download is saved and keeps the user settings', () async {
    var requests = 0;
    final client = await signedCatalogClient(catalogFiles(sourcePayload()), (
      options,
      handler,
    ) {
      requests++;
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: catalogFiles(sourcePayload()).json,
        ),
      );
    });
    addTearDown(() => client.close(force: true));
    final api = Api.withClient(client, publicKey: publicKey),
        data = await api.getDataDex();
    expect(data.source.json['schemaVersion'], CatalogSource.schemaVersion);
    expect(data.source.acquisitions, isNotEmpty);
    expect(CatalogStore().hasCurrentCatalog, isTrue);
    expect(CaughtPokemon().isCaught(1), isTrue);
    expect(Settings.flag(SettingKey.minimalGrinding), isTrue);
    await api.getDataDex();
    expect(requests, 1);
  });

  test('a response that is not raw bytes is refused', () async {
    final client = await signedCatalogClient(catalogFiles(sourcePayload()), (
      options,
      handler,
    ) {
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: utf8.decode(catalogFiles(sourcePayload()).json),
        ),
      );
    });
    addTearDown(() => client.close(force: true));
    final cached = CatalogStore().tryGetDexData();
    final result = await Api.withClient(
      client,
      publicKey: publicKey,
    ).getDataDex(noCache: true);
    expect(result, same(cached));
  });

  test(
    'a stalled download is cancelled, shares a refresh, and can be retried',
    () async {
      var requests = 0;
      CancelToken? stalledRequest;
      final client = await signedCatalogClient(catalogFiles(sourcePayload()), (
        options,
        handler,
      ) {
        requests++;
        if (requests == 1) {
          stalledRequest = options.cancelToken;
          unawaited(stalledRequest!.whenCancel.then(handler.reject));
          return;
        }
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: catalogFiles(sourcePayload()).json,
          ),
        );
      });
      addTearDown(() => client.close(force: true));
      final api = Api.withClient(
        client,
        publicKey: publicKey,
        requestTimeout: const Duration(milliseconds: 100),
      );
      final cached = CatalogStore().getDexData();

      expect(await Future.wait([api.getDataDex(), api.getDataDex()]), [
        cached,
        cached,
      ]);
      expect(requests, 1);
      expect(stalledRequest?.isCancelled, isTrue);
      expect(CatalogStore().hasCurrentCatalog, isFalse);

      expect(
        (await api.getDataDex()).source.json['schemaVersion'],
        CatalogSource.schemaVersion,
      );
      expect(requests, 2);
      expect(CatalogStore().hasCurrentCatalog, isTrue);
    },
  );

  test('a cache from an older catalog revision is refreshed once', () async {
    final store = CatalogStore();
    await store.setDexData(sourceFixture());
    await store.markCurrentRevision(revision: CatalogStore.catalogRevision - 1);
    expect(store.hasCurrentCatalog, isFalse);
    final refreshed = sourcePayload();
    refreshed['items']['737']['name'] = 'Drednawite';
    var requests = 0;
    final client = await signedCatalogClient(catalogFiles(refreshed), (
      options,
      handler,
    ) {
      requests++;
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: catalogFiles(refreshed).json,
        ),
      );
    });
    addTearDown(() => client.close(force: true));
    final api = Api.withClient(client, publicKey: publicKey);
    expect((await api.getDataDex()).items[737]!.name, 'Drednawite');
    expect(store.hasCurrentCatalog, isTrue);
    expect(CaughtPokemon().isCaught(1), isTrue);
    expect(Settings.flag(SettingKey.minimalGrinding), isTrue);
    await api.getDataDex();
    expect(requests, 1);
  });

  test(
    'offline refresh retains the old cache and retries on the next request',
    () async {
      var requests = 0;
      final client = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              requests++;
              handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.connectionError,
                ),
              );
            },
          ),
        );
      addTearDown(() => client.close(force: true));
      final api = Api.withClient(client, publicKey: publicKey);
      final cached = CatalogStore().getDexData();
      expect(await api.getDataDex(), same(cached));
      expect(await api.getDataDex(), same(cached));
      expect(requests, 2);
      expect(CatalogStore().hasCurrentCatalog, isFalse);
      expect(CaughtPokemon().isCaught(1), isTrue);
    },
  );

  test('unsupported downloads cannot overwrite a valid cache', () async {
    await CatalogStore().setDexData(sourceFixture());
    await CatalogStore().markCurrentRevision();
    final invalid = sourcePayload()
      ..['schemaVersion'] = CatalogSource.schemaVersion + 1;
    final client = await signedCatalogClient(catalogFiles(invalid), (
      options,
      handler,
    ) {
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: catalogFiles(invalid).json,
        ),
      );
    });
    addTearDown(() => client.close(force: true));
    final result = await Api.withClient(
      client,
      publicKey: publicKey,
    ).getDataDex(noCache: true);
    expect(result.source.json['schemaVersion'], CatalogSource.schemaVersion);
    expect(CatalogStore().getDexData().source.isPartial, isFalse);
    expect(CaughtPokemon().isCaught(1), isTrue);
  });
}
