import 'dart:typed_data';

import 'package:radicaldex/services/constant.dart';

/// The sprites of the catalog: the PNG images of data.json, put end to end in
/// sprites.bin after the 8 bytes of [magic].
///
/// data.json gives each image as a `[start, length]` range in the file, and
/// the size and SHA-256 of the pack in `assets.spritePack`. The signature of
/// data.json therefore covers the pack too.
class SpritePack {
  /// Wraps the sprites.bin [bytes].
  const SpritePack(this.bytes);

  /// A pack without images, for catalogs that have none.
  static final empty = SpritePack(Uint8List.fromList(magic));

  /// The first bytes of sprites.bin, `RDXSPR1` and a line feed. Without them
  /// the file would start with a PNG image, and tools would take it for one.
  static const magic = [0x52, 0x44, 0x58, 0x53, 0x50, 0x52, 0x31, 0x0A];

  /// The content of sprites.bin.
  final Uint8List bytes;

  /// Kinds of `assets` in data.json whose values are ranges in the pack.
  static const kinds = ['pokemon', 'shinyPokemon', 'items', 'trainers', 'npcs'];

  /// Returns the image at [range], a `[start, length]` list of data.json, as
  /// a view of [bytes]. Returns empty bytes when [range] is `null`.
  ///
  /// The ranges are checked by [check], so a valid catalog never throws.
  Uint8List image(Object? range) {
    if (range == null) return Uint8List(0);
    final [start as int, length as int] = range as List;
    return Uint8List.sublistView(bytes, start, start + length);
  }

  /// Checks that the pack starts with [magic] and that every range of
  /// [assets] is a PNG image of the pack, no
  /// larger than [Constant.maxImageSize] in either dimension.
  ///
  /// Only the PNG header is read, so the check stays cheap. Oversized images
  /// would otherwise use a lot of memory once decoded.
  void check(Map<Object?, Object?> assets) {
    for (var i = 0; i < magic.length; i++) {
      if (i >= bytes.length || bytes[i] != magic[i]) {
        throw const FormatException('This is not a sprite pack.');
      }
    }
    for (final kind in kinds) {
      final images = assets[kind];
      if (images == null) continue;
      if (images is! Map) throw FormatException('Invalid sprites: $kind');
      for (final range in images.values) {
        if (range is! List ||
            range.length != 2 ||
            range[0] is! int ||
            range[1] is! int) {
          throw FormatException('Invalid sprite range in $kind.');
        }
        final start = range[0] as int, length = range[1] as int;
        if (start < magic.length ||
            length < 24 ||
            start + length > bytes.length) {
          throw FormatException('Sprite range out of the pack in $kind.');
        }
        _checkHeader(ByteData.sublistView(bytes, start, start + 24));
      }
    }
  }

  static const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

  /// Checks the 24 first bytes of an image: the PNG signature, then the IHDR
  /// chunk with the width and height.
  static void _checkHeader(ByteData header) {
    for (var i = 0; i < _pngSignature.length; i++) {
      if (header.getUint8(i) != _pngSignature[i]) {
        throw const FormatException('Catalog images must be PNG files.');
      }
    }
    final width = header.getUint32(16), height = header.getUint32(20);
    if (width > Constant.maxImageSize || height > Constant.maxImageSize) {
      throw const FormatException('Catalog image is too large.');
    }
  }
}
