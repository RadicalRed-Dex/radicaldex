// Signs the catalog published in the RadicalRed-Dex/assets repository.
//
// Run from the app folder:
//
//   dart run tool/sign_catalog.dart keygen <private-key-file>
//     Creates the key pair once. Keep the private key file outside of any Git
//     repository, and put the printed public key in
//     `Constant.catalogPublicKey`.
//
//   dart run tool/sign_catalog.dart sign <private-key-file> <data.json>
//     Writes `<data.json>.sig`, to commit next to `data.json` at each update,
//     with the `sprites.bin` written by the exporter. Refuses a `sprites.bin`
//     whose size or SHA-256 is not the one that data.json gives.
//     Refuses a `catalogVersion` that is not above the last signed one, which
//     is kept in `<private-key-file>.last-signed`: the app refuses an older
//     catalog only if each publication raises the number. The same file can
//     be signed again.
//
//   dart run tool/sign_catalog.dart verify <public-key> <data.json>
//     Checks `<data.json>.sig` and `sprites.bin` as the app does.
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';

Future<void> main(List<String> args) async {
  final command = args.isEmpty ? '' : args.first;
  switch ((command, args.length)) {
    case ('keygen', 2):
      await _keygen(File(args[1]));
    case ('sign', 3):
      await _sign(File(args[1]), File(args[2]));
    case ('verify', 3):
      exitCode = await _verify(args[1], File(args[2])) ? 0 : 1;
    default:
      stderr.writeln(
        'Usage:\n'
        '  dart run tool/sign_catalog.dart keygen <private-key-file>\n'
        '  dart run tool/sign_catalog.dart sign <private-key-file> <data.json>\n'
        '  dart run tool/sign_catalog.dart verify <public-key> <data.json>',
      );
      exitCode = 64;
  }
}

final _algorithm = Ed25519();

Future<void> _keygen(File privateKeyFile) async {
  if (privateKeyFile.existsSync()) {
    stderr.writeln('${privateKeyFile.path} already exists, not overwritten.');
    exitCode = 1;
    return;
  }
  final keyPair = await _algorithm.newKeyPair();
  final seed = await keyPair.extractPrivateKeyBytes();
  final publicKey = await keyPair.extractPublicKey();
  // Create the file empty and readable by its owner only, then write the key.
  privateKeyFile.createSync(exclusive: true);
  if (!Platform.isWindows) {
    final chmod = Process.runSync('chmod', ['600', privateKeyFile.path]);
    if (chmod.exitCode != 0) {
      privateKeyFile.deleteSync();
      stderr.writeln(
        'Could not restrict ${privateKeyFile.path}: ${chmod.stderr}',
      );
      exitCode = 1;
      return;
    }
  }
  privateKeyFile.writeAsStringSync('${base64.encode(seed)}\n');
  stdout
    ..writeln('Private key written to ${privateKeyFile.path}.')
    ..writeln('Keep it secret and outside of any Git repository.')
    ..writeln('Public key, for Constant.catalogPublicKey:')
    ..writeln(base64.encode(publicKey.bytes));
}

Future<void> _sign(File privateKeyFile, File catalog) async {
  final seed = base64.decode(privateKeyFile.readAsStringSync().trim());
  final keyPair = await _algorithm.newKeyPairFromSeed(seed);
  final bytes = catalog.readAsBytesSync();
  final version = _catalogVersion(bytes);
  if (version == null) {
    stderr.writeln('${catalog.path} has no integer catalogVersion.');
    exitCode = 1;
    return;
  }
  if (!await _spritesMatch(catalog, bytes)) {
    exitCode = 1;
    return;
  }
  final digest = base64.encode((await Sha256().hash(bytes)).bytes);
  final record = File('${privateKeyFile.path}.last-signed');
  if (record.existsSync()) {
    final [lastVersion, lastDigest, ...] = record
        .readAsStringSync()
        .trim()
        .split(' ');
    final last = int.parse(lastVersion);
    if (version < last || (version == last && digest != lastDigest)) {
      stderr.writeln(
        'catalogVersion $version is not above the last signed one ($last). '
        'Raise catalogVersion in the export before signing.',
      );
      exitCode = 1;
      return;
    }
  }
  final signature = await _algorithm.sign(bytes, keyPair: keyPair);
  final output = File('${catalog.path}.sig');
  output.writeAsStringSync('${base64.encode(signature.bytes)}\n');
  record.writeAsStringSync('$version $digest\n');
  stdout.writeln(
    'Signature of catalogVersion $version written to ${output.path}.',
  );
}

/// Whether the sprites.bin next to [catalog] has the size and SHA-256 that
/// the data.json [bytes] give in `assets.spritePack`. Prints why otherwise.
Future<bool> _spritesMatch(File catalog, List<int> bytes) async {
  final sprites = File('${catalog.parent.path}/sprites.bin');
  if (!sprites.existsSync()) {
    stderr.writeln('${sprites.path} is missing.');
    return false;
  }
  final pack = (jsonDecode(utf8.decode(bytes)) as Map)['assets']?['spritePack'];
  final content = sprites.readAsBytesSync();
  final digest = (await Sha256().hash(content)).bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  if (pack is! Map ||
      pack['size'] != content.length ||
      pack['sha256'] != digest) {
    stderr.writeln(
      '${sprites.path} is not the sprite pack of ${catalog.path}.',
    );
    return false;
  }
  return true;
}

/// Returns the `catalogVersion` of the data.json [bytes], or `null`.
int? _catalogVersion(List<int> bytes) {
  try {
    final json = jsonDecode(utf8.decode(bytes));
    return json is Map<String, Object?> && json['catalogVersion'] is int
        ? json['catalogVersion']! as int
        : null;
  } on FormatException {
    return null;
  }
}

Future<bool> _verify(String publicKey, File catalog) async {
  final signature = base64.decode(
    File('${catalog.path}.sig').readAsStringSync().trim(),
  );
  final bytes = catalog.readAsBytesSync();
  final valid =
      await _spritesMatch(catalog, bytes) &&
      await _algorithm.verify(
        bytes,
        signature: Signature(
          signature,
          publicKey: SimplePublicKey(
            base64.decode(publicKey),
            type: KeyPairType.ed25519,
          ),
        ),
      );
  stdout.writeln(valid ? 'Valid signature.' : 'INVALID signature.');
  return valid;
}
