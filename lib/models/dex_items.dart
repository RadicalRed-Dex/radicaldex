import 'dart:typed_data';

/// A class representing an item
class DexItems {
  /// Creates an item.
  DexItems({
    required this.id,
    required this.name,
    required this.description,
    required this.sprite,
  });

  /// The ID of the item.
  final int id;

  /// The name of the item.
  final String name;

  /// The description of the item.
  final String description;

  /// The sprites of the item.
  final Uint8List sprite;
}
