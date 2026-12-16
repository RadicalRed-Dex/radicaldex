/// A class representing a level cap
class DexCaps {
  /// Creates a level cap.
  DexCaps({
    required this.id,
    required this.name,
    required this.normalCap,
    required this.hardcoreCap,
  });

  /// The ID of level cap.
  final int id;

  /// The name of the trainer indicating the level cap.
  final String name;

  /// The level cap in normal.
  final int normalCap;

  /// The level cap in hardcore mode.
  final int hardcoreCap;
}
