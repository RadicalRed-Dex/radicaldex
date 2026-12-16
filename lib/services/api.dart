import 'dart:async';
import 'dart:convert';
import 'dart:io' show TlsException;

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/sprite_pack.dart';
import 'package:radicaldex/services/constant.dart';
import 'package:radicaldex/services/crash_reports.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/startup_trace.dart';
import 'package:radicaldex/services/catalog_importer.dart';
import 'package:sentry_dio/sentry_dio.dart';

/// Downloads the Radical Red catalog and keeps it in the local cache.
///
/// A singleton: every `Api()` call returns the same instance, or the one set
/// by [override] in tests.
class Api {
  Api._()
    : _client = null,
      _requestTimeout = defaultRequestTimeout,
      _publicKey = Constant.catalogPublicKey;

  /// Maximum duration of a whole catalog download.
  ///
  /// Long enough for the catalog, about 10 MB with its sprites, on a slow
  /// mobile connection. Stalled
  /// connections are stopped sooner by the Dio connect and receive timeouts.
  static const defaultRequestTimeout = Duration(minutes: 2);

  /// Creates an instance that uses [client] instead of the default Dio client,
  /// and checks signatures with [_publicKey]. For tests only.
  @visibleForTesting
  Api.withClient(
    Dio client, {
    required this._publicKey,
    this._requestTimeout = defaultRequestTimeout,
  }) : _client = client;
  static final _instance = Api._();
  static Api? _override;

  /// Returns the shared [Api] instance.
  factory Api() => _override ?? _instance;

  /// Makes `Api()` return [api] instead of the shared instance, or the shared
  /// instance again when `null`. For tests only.
  @visibleForTesting
  static set override(Api? api) => _override = api;

  final Dio? _client;
  final Duration _requestTimeout;

  /// Base64 Ed25519 public key that signs the catalog. Every catalog must be
  /// signed with it.
  final String _publicKey;
  late final Dio _dio = _client ?? _getDio();

  /// The store of the catalog cache and of the installed catalog records.
  final store = CatalogStore();
  Future<DexData>? _refresh;

  /// Creates the Dio client, traced by Sentry.
  ///
  /// The connect timeout limits the time to reach the server. The receive
  /// timeout limits the time without receiving any data, so a slow but active
  /// download is not interrupted.
  Dio _getDio() {
    final options = BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    );
    // Failed responses are reported by [_report], which filters them.
    return Dio(options)..addSentry(captureFailedRequests: false);
  }

  /// Returns the catalog: the local cache when it matches the current import
  /// revision, otherwise a fresh download.
  ///
  /// To force a download, set [noCache] to `true`. Newer catalogs published
  /// while a cache exists are found by [checkForUpdate].
  Future<DexData> getDataDex({bool noCache = false}) async {
    await store.ensureCatalogLoaded();
    final cached = store.tryGetDexData();
    if (!noCache && cached != null && store.hasCurrentCatalog) {
      StartupTrace.mark('catalog.cache_hit');
      return cached;
    }
    return _refresh ??= _downloadCatalog(cached).whenComplete(() {
      _refresh = null;
    });
  }

  /// Whether a newer catalog was saved during this session. It is used from
  /// the next launch.
  bool _updateReady = false;
  Future<CatalogUpdate>? _check;

  /// Looks for a newer published catalog by comparing its signature, about
  /// 90 bytes, with the stored one.
  ///
  /// A newer catalog is downloaded, verified and saved to the cache file. The
  /// screens keep the catalog in memory until the next launch, unless there
  /// was none. Concurrent calls share one check.
  Future<CatalogUpdate> checkForUpdate() =>
      _check ??= _checkForUpdate().whenComplete(() => _check = null);

  Future<CatalogUpdate> _checkForUpdate() async {
    final refresh = _refresh;
    if (refresh != null) {
      try {
        await refresh;
      } catch (_) {
        return CatalogUpdate.failed;
      }
    }
    if (_updateReady) return CatalogUpdate.ready;
    final cancelToken = CancelToken();
    String? signature;
    try {
      signature = await _downloadSignature(cancelToken);
      if (signature == store.getCatalogSignature() &&
          store.hasCurrentRevision) {
        StartupTrace.mark('catalog.unchanged');
        return CatalogUpdate.upToDate;
      }
      final (:data, :bytes) = await _fetchCatalog(signature, cancelToken);
      await store.ensureCatalogLoaded();
      if (store.tryGetDexData() == null) {
        await store.setDexData(data, bytes: bytes);
      } else {
        await store.saveCatalogFile(data, bytes: bytes);
        _updateReady = true;
      }
      await _recordInstalled(data, signature);
      return _updateReady ? CatalogUpdate.ready : CatalogUpdate.applied;
    } catch (error, stack) {
      await _report(error, stack, signature);
      return CatalogUpdate.failed;
    }
  }

  Future<DexData> _downloadCatalog(DexData? cached) async {
    final cancelToken = CancelToken();
    String? signature;
    try {
      signature = await _downloadSignature(cancelToken);
      final (:data, :bytes) = await _fetchCatalog(signature, cancelToken);
      await StartupTrace.measureAsync(
        'catalog.persist',
        () => store.setDexData(data, bytes: bytes),
      );
      await _recordInstalled(data, signature);
      return data;
    } catch (error, stack) {
      await _report(error, stack, signature);
      if (cached != null) {
        StartupTrace.mark('catalog.cache_fallback');
        return cached;
      }
      rethrow;
    }
  }

  /// Records the revision, [signature] and publication number of the catalog
  /// [data] that was just saved.
  Future<void> _recordInstalled(DexData data, String signature) async {
    await store.recordInstalledCatalog(
      signature: signature,
      version: data.source.catalogVersion,
    );
  }

  /// Downloads data.json and sprites.bin, then checks them against
  /// [signature] and imports them in a background isolate.
  ///
  /// A catalog whose publication number is lower than the installed one is
  /// refused: an old signed catalog served again would otherwise undo a fix.
  /// An equal number is accepted, as a new import revision downloads the
  /// same catalog again.
  ///
  /// Returns the catalog and the data.json bytes it was read from. The
  /// sprites.bin bytes are in the catalog.
  Future<({DexData data, Uint8List bytes})> _fetchCatalog(
    String signature,
    CancelToken cancelToken,
  ) async {
    final [
      json,
      sprites,
    ] = await StartupTrace.measureAsync(
      'catalog.network',
      () => Future.wait([
        _download(Constant.githubDataUrl, cancelToken),
        _download(Constant.githubSpritesUrl, cancelToken),
      ]),
    ).timeout(
      _requestTimeout,
      onTimeout: () {
        cancelToken.cancel('Catalog download timed out');
        throw TimeoutException('Catalog download timed out', _requestTimeout);
      },
    );
    final data = await _importCatalog((
      json: json,
      sprites: sprites,
      signature: signature,
      publicKey: _publicKey,
    )).timeout(const Duration(seconds: 30));
    if (data.source.catalogVersion < store.getCatalogVersion()) {
      throw const CatalogSignatureException(
        'The catalog is older than the installed one.',
      );
    }
    return (data: data, bytes: json);
  }

  /// Downloads the catalog file at [url].
  Future<Uint8List> _download(String url, CancelToken cancelToken) async {
    final response = await _dio.get<List<int>>(
      url,
      cancelToken: cancelToken,
      // Stops a response larger than the expected file before it fills the
      // memory.
      onReceiveProgress: (received, total) {
        if (received > Constant.maxCatalogBytes ||
            total > Constant.maxCatalogBytes) {
          cancelToken.cancel(_tooLarge);
        }
      },
      options: Options(
        headers: Constant.headers,
        responseType: ResponseType.bytes,
      ),
    );
    if (response.statusCode != 200) {
      throw StateError('Unexpected response for $url: ${response.statusCode}');
    }
    final payload = response.data;
    if (payload == null) throw FormatException('Empty response for $url.');
    return payload is Uint8List ? payload : Uint8List.fromList(payload);
  }

  /// Reports [error] unless it is an expected connection failure.
  ///
  /// A refused [signature] is reported only when the same signature is
  /// refused twice: right after a publication, the CDN can briefly serve the
  /// new signature with the previous data.json.
  Future<void> _report(
    Object error,
    StackTrace stack,
    String? signature,
  ) async {
    if (isNetworkFailure(error)) return;
    if (error is CatalogSignatureException && signature != null) {
      if (store.getRejectedSignature() != signature) {
        await store.setRejectedSignature(signature);
        return;
      }
    }
    CrashReports.capture(error, stack);
  }

  /// Downloads the base64 signature published next to the catalog.
  Future<String> _downloadSignature(CancelToken cancelToken) async {
    final response = await _dio
        .get<String>(
          Constant.githubSignatureUrl,
          cancelToken: cancelToken,
          // A valid signature is 88 characters: anything much larger is
          // stopped before it is downloaded in full.
          onReceiveProgress: (received, total) {
            if (received > _maxSignatureBytes || total > _maxSignatureBytes) {
              cancelToken.cancel(_tooLarge);
            }
          },
          options: Options(
            headers: Constant.headers,
            responseType: ResponseType.plain,
          ),
        )
        .timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            cancelToken.cancel('Signature download timed out');
            throw TimeoutException('Signature download timed out');
          },
        );
    if (response.statusCode != 200) {
      throw StateError('Unexpected signature response: ${response.statusCode}');
    }
    final signature = (response.data ?? '').trim();
    if (signature.length > 128) {
      throw const CatalogSignatureException('The signature is too long.');
    }
    return signature;
  }

  static const _maxSignatureBytes = 1024;
  static const _tooLarge = 'Download is too large';

  /// Whether [error] comes from the connection rather than from the catalog.
  ///
  /// A refused TLS certificate and an oversized download are reported: they
  /// can mean that the connection is intercepted. Dio reports a refused
  /// certificate as an unknown error wrapping a [TlsException], such as a
  /// `HandshakeException`.
  @visibleForTesting
  static bool isNetworkFailure(Object error) =>
      error is TimeoutException ||
      (error is DioException &&
          error.type != DioExceptionType.badResponse &&
          error.type != DioExceptionType.badCertificate &&
          error.error is! TlsException &&
          error.error != _tooLarge);
}

/// Result of [Api.checkForUpdate].
enum CatalogUpdate {
  /// The published catalog is the one stored.
  upToDate,

  /// A newer catalog was saved and is used from the next launch.
  ready,

  /// A catalog was downloaded and is already in use, as none was loaded.
  applied,

  /// The check failed, for example without a connection.
  failed,
}

/// Raised when the catalog signature is missing, malformed or does not match,
/// or when the signed catalog is older than the installed one.
class CatalogSignatureException implements Exception {
  /// Creates the exception with its [message].
  const CatalogSignatureException(this.message);

  /// Why the signature was refused.
  final String message;

  @override
  String toString() => 'CatalogSignatureException: $message';
}

/// The downloaded data.json and sprites.bin, with the signature of
/// data.json to check against [publicKey].
typedef _CatalogPayload = ({
  Uint8List json,
  Uint8List sprites,
  String signature,
  String publicKey,
});

/// Checks that [signature] (base64) is the Ed25519 signature of [bytes] by
/// [publicKey] (base64). Throws [CatalogSignatureException] otherwise.
@visibleForTesting
Future<void> verifyCatalogSignature(
  List<int> bytes,
  String signature,
  String publicKey,
) async {
  final List<int> signatureBytes, keyBytes;
  try {
    signatureBytes = base64.decode(signature);
    keyBytes = base64.decode(publicKey);
  } on FormatException {
    throw const CatalogSignatureException('The signature is not base64.');
  }
  if (signatureBytes.length != 64 || keyBytes.length != 32) {
    throw const CatalogSignatureException('The signature has a wrong size.');
  }
  final valid = await Ed25519().verify(
    bytes,
    signature: Signature(
      signatureBytes,
      publicKey: SimplePublicKey(keyBytes, type: KeyPairType.ed25519),
    ),
  );
  if (!valid) {
    throw const CatalogSignatureException('The catalog signature is invalid.');
  }
}

Future<DexData> _importCatalog(_CatalogPayload payload) async {
  const label = 'Import Radical Dex catalog';
  if (!StartupTrace.isRecording) {
    return compute(_decodeCatalog, payload, debugLabel: label);
  }
  final result = await StartupTrace.measureAsync(
    'catalog.import_isolate_round_trip',
    () => compute(_measuredDecode, payload, debugLabel: label),
  );
  StartupTrace.addWorkerPhases('download_worker', result.phases);
  return result.value;
}

Future<StartupWorkerResult<DexData>> _measuredDecode(_CatalogPayload payload) =>
    StartupTrace.worker(
      'catalog.import_worker_total',
      () => _decodeCatalog(payload),
    );

/// Checks that [sprites] has the size and SHA-256 that the signed catalog
/// [json] gives in `assets.spritePack`. Throws [CatalogSignatureException]
/// otherwise.
@visibleForTesting
Future<void> verifySpritePack(JsonMap json, Uint8List sprites) async {
  final pack = json['assets'] is Map ? json['assets']['spritePack'] : null;
  if (pack is! Map || pack['size'] != sprites.length) {
    throw const CatalogSignatureException('The sprite pack does not match.');
  }
  final digest = await Sha256().hash(sprites);
  final hex = [
    for (final byte in digest.bytes) byte.toRadixString(16).padLeft(2, '0'),
  ].join();
  if (pack['sha256'] != hex) {
    throw const CatalogSignatureException('The sprite pack does not match.');
  }
}

Future<DexData> _decodeCatalog(_CatalogPayload request) async {
  // The signature covers the exact bytes of data.json, which give the
  // SHA-256 of sprites.bin.
  await StartupTrace.measureAsync(
    'catalog.signature',
    () => verifyCatalogSignature(
      request.json,
      request.signature,
      request.publicKey,
    ),
  );
  final json = CatalogImporter.decodeJson(request.json);
  await StartupTrace.measureAsync(
    'catalog.sprite_digest',
    () => verifySpritePack(json, request.sprites),
  );
  return CatalogImporter.read(json, SpritePack(request.sprites));
}
