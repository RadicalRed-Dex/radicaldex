/// A class representing an ability in Pokémon
class DexAbilities {
  /// Creates an ability.
  DexAbilities({
    required this.id,
    required this.names,
    required this.description,
  });

  /// The ID of the ability.
  final int id;

  /// The name of the ability.
  ///
  /// *In case several abilities have the same effect there may be more than one name.*
  final List<String> names;

  /// The description of the ability.
  final String description;
}
