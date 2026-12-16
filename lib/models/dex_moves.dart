/// A class representing a pokemon moves
class DexMoves {
  /// ID of Hidden Power, whose type depends on the Pokémon's IVs.
  static const hiddenPowerId = 237;

  /// Whether the type of this move depends on the Pokémon, so its stored
  /// type should not be shown.
  bool get hasVariableType => id == hiddenPowerId;

  /// Creates a move.
  DexMoves({
    required this.id,
    required this.name,
    required this.power,
    required this.type,
    required this.accuracy,
    required this.pp,
    required this.secondaryEffectChance,
    required this.priority,
    required this.split,
    required this.description,
  });

  /// The ID of the move.
  final int id;

  /// The name of the move.
  final String name;

  /// The power of the attack.
  final int power;

  /// The type ID of the move.
  final int type;

  /// The accuracy of the move.
  final int accuracy;

  /// The PP of the move.
  final int pp;

  /// The accuracy secondary effect of the move (eg. burn, poison....).
  final int secondaryEffectChance;

  /// The priority of the move.
  ///
  /// The higher the value, the higher the priority the attack is executed.
  final int priority;

  /// The category of the action.
  ///
  /// Values :
  ///   - 0 : Physical
  ///   - 1 : Special
  ///   - 2 : Status
  final int split;

  /// The description of the move.
  final String description;
}
