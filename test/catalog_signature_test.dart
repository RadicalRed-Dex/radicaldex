import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/services/api.dart';
import 'package:radicaldex/services/catalog_importer.dart';
import 'package:radicaldex/services/constant.dart';
import 'package:radicaldex/services/catalog_store.dart';

import 'support/area_fixture.dart';
import 'support/catalog_builder.dart';
import 'support/fixture.dart';

import 'package:radicaldex/services/settings.dart';

void main() {
  late Directory directory;
  late String publicKey;
  late SimpleKeyPair keyPair;
  final files = catalogFiles(sourcePayload());
  final catalog = files.json;

  Future<String> sign(List<int> bytes) async =>
      base64.encode((await Ed25519().sign(bytes, keyPair: keyPair)).bytes);

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_signature_');
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => directory.path,
        );
    await CatalogStore().open();
    CatalogStore().useMemoryCatalog();
    keyPair = await Ed25519().newKeyPairFromSeed(List.filled(32, 7));
    publicKey = base64.encode((await keyPair.extractPublicKey()).bytes);
  });
  setUp(() async {
    await Hive.box<String>(Settings.boxName).clear();
    await CatalogStore().clearCatalogMetadata();
    await CatalogStore().setDexData(areaFixture());
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  /// A client that serves [signature], the data.json [body] and the
  /// [sprites], and records the URLs.
  Dio client(
    String signature,
    List<int> body,
    List<String> urls, {
    List<int>? sprites,
  }) {
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            urls.add(options.uri.toString());
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: switch (options.uri.toString()) {
                  Constant.githubSignatureUrl => '$signature\n',
                  Constant.githubSpritesUrl => sprites ?? files.sprites,
                  _ => body,
                },
              ),
            );
          },
        ),
      );
    addTearDown(() => dio.close(force: true));
    return dio;
  }

  test('a signed catalog is accepted', () async {
    final signature = await sign(catalog);
    final urls = <String>[];
    final api = Api.withClient(
      client(signature, catalog, urls),
      publicKey: publicKey,
    );
    final data = await api.getDataDex(noCache: true);
    expect(data.source.json['schemaVersion'], CatalogSource.schemaVersion);
    expect(CatalogStore().getCatalogSignature(), signature);
    expect(urls, [
      Constant.githubSignatureUrl,
      Constant.githubDataUrl,
      Constant.githubSpritesUrl,
    ]);
  });

  test('modified sprites are refused and the cache is kept', () async {
    final cached = CatalogStore().getDexData();
    final tampered = [...files.sprites]..[files.sprites.length - 2] ^= 1;
    final api = Api.withClient(
      client(await sign(catalog), catalog, [], sprites: tampered),
      publicKey: publicKey,
    );
    expect(await api.getDataDex(noCache: true), same(cached));
    expect(CatalogStore().getCatalogSignature(), isNull);
    await expectLater(
      verifySpritePack(CatalogImporter.decodeJson(catalog), files.sprites),
      completes,
    );
  });

  test('an unchanged signature skips the catalog download', () async {
    final signature = await sign(catalog);
    final urls = <String>[];
    final api = Api.withClient(
      client(signature, catalog, urls),
      publicKey: publicKey,
    );
    await api.getDataDex(noCache: true);
    urls.clear();
    expect(await api.checkForUpdate(), CatalogUpdate.upToDate);
    expect(urls, [Constant.githubSignatureUrl]);
  });

  test('a newer catalog is saved for the next launch', () async {
    final first = await sign(catalog);
    await Api.withClient(
      client(first, catalog, []),
      publicKey: publicKey,
    ).getDataDex(noCache: true);
    final inMemory = CatalogStore().getDexData();

    final payload = sourcePayload();
    payload['items']['737']['name'] = 'Updated item';
    final newer = catalogFiles(payload).json;
    final signature = await sign(newer);
    final api = Api.withClient(
      client(signature, newer, []),
      publicKey: publicKey,
    );
    expect(await api.checkForUpdate(), CatalogUpdate.ready);
    expect(await api.checkForUpdate(), CatalogUpdate.ready);
    expect(CatalogStore().getDexData(), same(inMemory));
    expect(CatalogStore().getCatalogSignature(), signature);
    final file = File('${directory.path}/catalog.json');
    expect(file.readAsStringSync(), contains('Updated item'));
    final pack = directory.listSync().whereType<File>().where(
      (file) => file.path.endsWith('.sprites'),
    );
    expect(pack.single.readAsBytesSync(), files.sprites);
  });

  test(
    'a refused signature is reported only when it is refused again',
    () async {
      final signature = await sign(catalog);
      final tampered = [...catalog]..[catalog.length - 2] ^= 1;
      final api = Api.withClient(
        client(signature, tampered, []),
        publicKey: publicKey,
      );
      expect(await api.checkForUpdate(), CatalogUpdate.failed);
      expect(CatalogStore().getRejectedSignature(), signature);
    },
  );

  test('a modified catalog is refused and the cache is kept', () async {
    final cached = CatalogStore().getDexData();
    final signature = await sign(catalog);
    final tampered = [...catalog]..[catalog.length - 2] ^= 1;
    final api = Api.withClient(
      client(signature, tampered, []),
      publicKey: publicKey,
    );
    expect(await api.getDataDex(noCache: true), same(cached));
    expect(CatalogStore().getDexData(), same(cached));
    expect(CatalogStore().getCatalogSignature(), isNull);
  });

  test('an older catalog is refused and an equal one accepted', () async {
    List<int> publication(int version) =>
        catalogFiles(sourcePayload()..['catalogVersion'] = version).json;
    final current = publication(3);
    await Api.withClient(
      client(await sign(current), current, []),
      publicKey: publicKey,
    ).getDataDex(noCache: true);
    expect(CatalogStore().getCatalogVersion(), 3);
    final installed = CatalogStore().getCatalogSignature();

    final older = publication(2);
    final refused = Api.withClient(
      client(await sign(older), older, []),
      publicKey: publicKey,
    );
    expect(await refused.checkForUpdate(), CatalogUpdate.failed);
    expect(CatalogStore().getCatalogSignature(), installed);
    expect(CatalogStore().getCatalogVersion(), 3);

    final same = [...publication(3), 0x20];
    final accepted = Api.withClient(
      client(await sign(same), same, []),
      publicKey: publicKey,
    );
    expect(await accepted.checkForUpdate(), CatalogUpdate.ready);
    expect(CatalogStore().getCatalogVersion(), 3);
  });

  test('a malformed signature is refused', () async {
    await expectLater(
      verifyCatalogSignature(catalog, 'not base64!', publicKey),
      throwsA(isA<CatalogSignatureException>()),
    );
    await expectLater(
      verifyCatalogSignature(catalog, base64.encode([1, 2, 3]), publicKey),
      throwsA(isA<CatalogSignatureException>()),
    );
    await verifyCatalogSignature(catalog, await sign(catalog), publicKey);
  });
}
