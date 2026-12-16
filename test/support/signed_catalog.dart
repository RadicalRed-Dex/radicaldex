import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:radicaldex/services/constant.dart';

final _keyPair = Ed25519().newKeyPairFromSeed(List.filled(32, 7));

/// Base64 public key of the key pair that signs the test catalogs.
Future<String> testPublicKey() async =>
    base64.encode((await (await _keyPair).extractPublicKey()).bytes);

/// Returns the base64 signature of [bytes] by the test key pair.
Future<String> signTestCatalog(List<int> bytes) async =>
    base64.encode((await Ed25519().sign(bytes, keyPair: await _keyPair)).bytes);

/// A client that answers the signature request with the test signature of
/// the data.json of [files], and the sprites.bin request with its sprites.
/// The data.json requests are passed to [onCatalog].
Future<Dio> signedCatalogClient(
  ({Uint8List json, Uint8List sprites}) files,
  void Function(RequestOptions options, RequestInterceptorHandler handler)
  onCatalog,
) async {
  final signature = await signTestCatalog(files.json);
  return Dio()
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final data = switch (options.uri.toString()) {
            Constant.githubSignatureUrl => '$signature\n',
            Constant.githubSpritesUrl => files.sprites,
            _ => null,
          };
          if (data == null) return onCatalog(options, handler);
          handler.resolve(
            Response(requestOptions: options, statusCode: 200, data: data),
          );
        },
      ),
    );
}
