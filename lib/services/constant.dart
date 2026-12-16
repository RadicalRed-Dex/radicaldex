/// App-wide constants: remote URLs, HTTP headers and download limits.
///
/// The Sentry DSN is not stored here: it is injected at build time, see
/// `CrashReports.dsn`.
class Constant {
  /// Largest download accepted for each catalog file, data.json and
  /// sprites.bin, in bytes.
  static const maxCatalogBytes = 32 * 1024 * 1024;

  /// Largest width or height accepted for a catalog image, in pixels.
  static const maxImageSize = 1024;

  /// Base URL of the GitHub repository that hosts the catalog and its assets.
  static const githubUrl =
      'https://raw.githubusercontent.com/RadicalRed-Dex/assets/master';

  /// URL of the catalog file downloaded by [Api].
  static const githubDataUrl = '$githubUrl/data.json';

  /// URL of the base64 Ed25519 signature of [githubDataUrl].
  static const githubSignatureUrl = '$githubDataUrl.sig';

  /// URL of the sprite pack of the catalog, whose size and SHA-256 are in
  /// the signed [githubDataUrl].
  static const githubSpritesUrl = '$githubUrl/sprites.bin';

  /// Base64 Ed25519 public key that signs the catalog, printed by
  /// `dart run tool/sign_catalog.dart keygen`. A catalog that is not signed
  /// with it is refused.
  static const catalogPublicKey =
      'e8EA3/Ci1xfZpfiVMZtt2np3pR3MUdC4MKcfhlqVp20=';

  /// HTTP headers sent with catalog requests.
  static const headers = {'User-Agent': 'RadicalDex (Flutter app)'};
}
