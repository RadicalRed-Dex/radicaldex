/// A ROM selector, not an ability ID or the result of a random choice.
enum TrainerAbilitySelection {
  normalFirst,
  normalSecond,
  hidden,
  randomNormal,
  randomAny,
  unknown,
}

/// A class representing a trainer's Pokémon
class DexPokemons {
  /// Creates a trainer's Pokémon.
  DexPokemons({
    required this.species,
    required this.nature,
    required this.ability,
    required this.level,
    required this.item,
    required this.moves,
    required this.ivs,
    required this.evs,
    this.shiny = false,
    this.levelDefinition,
  });

  /// The ID of the Pokémon.
  final int species;

  /// The nature ID of the Pokémon.
  final int nature;

  /// Raw ROM selector: 0/1 normal, 2 hidden, 3 random normal, 4 random any.
  /// Unknown future values are preserved as well.
  final int ability;

  /// The level of the Pokémon.
  final int level;

  /// The item of the Pokémon.
  final int? item;

  /// The IDs of the Pokémon's moves.
  final List<int> moves;

  /// Six IV values, or an empty list when the source marks them unknown.
  final List<int> ivs;

  /// Six EV values, or an empty list when the source marks them unknown.
  final List<int> evs;

  /// Whether the Pokémon is shiny.
  final bool shiny;

  /// The level definition from data.json: fixed, relative to the current cap,
  /// or variable. The numeric level field is 0 when the level is not fixed.
  final Map<String, dynamic>? levelDefinition;

  /// Resolves a trainer level [definition]: fixed, relative to the level
  /// cap, or relative to the player's highest party level.
  ///
  /// Returns `null` when the definition is incomplete or a required value is
  /// missing. Results are clamped to 1–100 for level caps and 1–250 for party
  /// levels.
  static int? resolveTrainerLevel(
    Map<String, dynamic> definition, {
    int? levelCap,
    int? partyMaximumLevel,
    bool? hallOfFame,
  }) {
    if (definition['calculationIncomplete'] == true) return null;
    if (definition['kind'] == 'fixed') return definition['value'] as int;
    if (definition['kind'] == 'playerPartyMaximum' &&
        partyMaximumLevel != null) {
      final beforeHall = definition['beforeHallOfFameAdjustment'] as int?;
      if (beforeHall != null && hallOfFame == null) return null;
      return (partyMaximumLevel +
              (definition['adjustment'] as int? ?? 0) +
              (hallOfFame == false ? beforeHall ?? 0 : 0))
          .clamp(1, 250)
          .toInt();
    }
    if (definition['kind'] == 'levelCap' && levelCap != null) {
      return (levelCap + (definition['adjustment'] as int? ?? 0))
          .clamp(1, 100)
          .toInt();
    }
    return null;
  }

  /// The ability selector of [ability], as an enum.
  TrainerAbilitySelection get abilitySelection => switch (ability) {
    0 => TrainerAbilitySelection.normalFirst,
    1 => TrainerAbilitySelection.normalSecond,
    2 => TrainerAbilitySelection.hidden,
    3 => TrainerAbilitySelection.randomNormal,
    4 => TrainerAbilitySelection.randomAny,
    _ => TrainerAbilitySelection.unknown,
  };

  /// Relative level codes must be resolved before calculating stats.
  /// The special level 250 is displayed as-is but uses level-one stats.
  int get levelForStats {
    if (level <= 0) {
      throw StateError('Resolve the trainer level before calculating stats.');
    }
    return level == 250 ? 1 : level;
  }
}
