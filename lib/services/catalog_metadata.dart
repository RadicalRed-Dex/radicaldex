import 'dart:convert';
import 'dart:io';

/// What the app records about the stored catalog: the import revision it was
/// saved with, its signature and publication number, and the last refused
/// signature.
///
/// Kept in catalog.meta.json next to catalog.json, so that it shares the
/// lifetime and backup rules of the catalog rather than those of the
/// settings.
class CatalogMetadata {
  /// Creates the record. The defaults describe a device with no catalog.
  const CatalogMetadata({
    this.revision = 0,
    this.signature,
    this.version = 0,
    this.rejectedSignature,
  });

  /// Reads the record at [path]. Returns the empty record when the file is
  /// missing or damaged, so that the catalog is downloaded again.
  static Future<CatalogMetadata> read(String path) async {
    try {
      final json = jsonDecode(await File(path).readAsString());
      if (json is! Map<String, Object?>) return const CatalogMetadata();
      return CatalogMetadata(
        revision: json['revision'] is int ? json['revision']! as int : 0,
        signature: json['signature'] as String?,
        version: json['version'] is int ? json['version']! as int : 0,
        rejectedSignature: json['rejectedSignature'] as String?,
      );
    } on FileSystemException {
      return const CatalogMetadata();
    } on FormatException {
      return const CatalogMetadata();
    } on TypeError {
      return const CatalogMetadata();
    }
  }

  /// Import revision of the stored catalog, or 0 when none was recorded.
  final int revision;

  /// Signature of the stored catalog, or `null` before the first download.
  final String? signature;

  /// Publication number of the stored catalog, or 0 when none was recorded.
  final int version;

  /// The last refused catalog signature, or `null`.
  final String? rejectedSignature;

  /// Returns a copy with the given fields replaced.
  CatalogMetadata copyWith({
    int? revision,
    String? signature,
    int? version,
    String? rejectedSignature,
  }) => CatalogMetadata(
    revision: revision ?? this.revision,
    signature: signature ?? this.signature,
    version: version ?? this.version,
    rejectedSignature: rejectedSignature ?? this.rejectedSignature,
  );

  /// Writes the record to [path] through a temporary file, so that a crash
  /// never leaves half a file.
  Future<void> write(String path) async {
    final temporary = File('$path.tmp');
    await temporary.writeAsString(
      jsonEncode({
        'revision': revision,
        'signature': ?signature,
        'version': version,
        'rejectedSignature': ?rejectedSignature,
      }),
      flush: true,
    );
    await temporary.rename(path);
  }
}
