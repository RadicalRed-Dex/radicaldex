import 'dart:typed_data';

/// Normal and shiny PNG sprites of a species, with their dominant color.
class DexSprites {
  /// Creates sprites with their dominant ARGB colors.
  const DexSprites({
    required this.image,
    required this.color,
    required this.shiny,
    required this.shinyColor,
  });

  /// The PNG image.
  final Uint8List image;

  /// The shiny PNG image.
  final Uint8List shiny;

  /// The dominant ARGB color of [image], computed by the catalog exporter.
  final int color;

  /// The dominant ARGB color of [shiny], computed by the catalog exporter.
  final int shinyColor;
}
