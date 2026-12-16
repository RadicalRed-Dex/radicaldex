import 'dart:math';

import 'package:radicaldex/models/stat.dart';

/// A class representing a species
class DexSpecies {
  /// National Pokédex number of Shedinja, whose HP is always 1.
  static const shedinjaDexId = 292;

  /// Whether the HP of this species is always 1, whatever its stats.
  bool get hasOneHp => dexID == shedinjaDexId;

  /// Creates a species.
  DexSpecies({
    required this.id,
    required this.name,
    required this.stats,
    required this.type,
    required this.abilities,
    required this.eggGroup,
    required this.levelupMoves,
    required this.evolutions,
    required this.tmMoves,
    required this.tutorMoves,
    required this.dexID,
    required this.ancestor,
    required this.eggMoves,
    required this.catchRate,
    required this.baseXp,
    required this.step2Hatch,
    required this.baseHappiness,
    required this.evs,
  });

  /// The ID of the species.
  final int id;

  /// The name of the species.
  final String name;

  /// The statistics of the species.
  final DexSpeciesStats stats;

  /// The list of types of the species.
  final List<int> type;

  /// The list of abilities that the species may have.
  ///
  /// Index:
  ///   - 0 : Hidden Ability
  ///   - 1 : Ability A
  ///   - 2 : Ability B
  final List<DexSpeciesAbilities> abilities;

  /// The groups of species that the specie can breed with.
  final List<int> eggGroup;

  /// The list of moves obtainable by leveling up.
  final List<DexSpeciesMoves> levelupMoves;

  /// The list of possible evolutions of the species.
  final List<DexSpeciesEvolutions> evolutions;

  /// The list of moves obtainable with TMs.
  final List<int> tmMoves;

  /// The list of moves obtainable through learning from a tutor.
  final List<int> tutorMoves;

  /// The pokedex ID of the species.
  final int dexID;

  /// The original species (before evolution).
  final int ancestor;

  /// The list of moves obtainable through breeding.
  final List<int> eggMoves;

  /// The catch rate of the species.
  final int catchRate;

  /// The base experience value gained during combat.
  final int baseXp;

  /// The number of steps needed for the egg to hatch.
  final int step2Hatch;

  /// The base happiness value of the species.
  final int baseHappiness;

  /// EVs win by defeating the species.
  final List<int> evs;

  /// The pokedex ID of the species in String format
  String get dexIDs => "0" * min(4 - dexID.toString().length, 2) + "$dexID";
}

/// A class representing a species statistics
class DexSpeciesStats {
  /// Creates the base stats of a species.
  DexSpeciesStats({
    required this.hp,
    required this.atk,
    required this.def,
    required this.spe,
    required this.spA,
    required this.spD,
  });

  /// The `HP` stat.
  final int hp;

  /// The `Attack` stat.
  final int atk;

  /// The `Defense` stat.
  final int def;

  /// The `Speed` stat.
  final int spe;

  /// The `Special Attack` stat.
  final int spA;

  /// The `Special Defense` stat.
  final int spD;

  /// The sum of the six base stats.
  int get total => hp + atk + def + spe + spA + spD;

  /// The base value of [stat].
  int of(Stat stat) => switch (stat) {
    Stat.hp => hp,
    Stat.attack => atk,
    Stat.defense => def,
    Stat.speed => spe,
    Stat.specialAttack => spA,
    Stat.specialDefense => spD,
  };

  /// Create a new `DexSpeciesStats` from json object.
  factory DexSpeciesStats.fromJson(List<int> json) => DexSpeciesStats(
    hp: json[0],
    atk: json[1],
    def: json[2],
    spe: json[3],
    spA: json[4],
    spD: json[5],
  );

  /// A json representation of this object.
  List<int> toJson() => [hp, atk, def, spe, spA, spD];
}

/// A class representing a species ability
class DexSpeciesAbilities {
  /// Creates a reference to an ability of a species.
  DexSpeciesAbilities({
    required this.abilityId,
    required this.abilityNameIndex,
  });

  /// The ID of the ability.
  final int abilityId;

  /// The index in the list of ability names.
  final int abilityNameIndex;
}

/// A class representing a species move
class DexSpeciesMoves {
  /// Creates a level-up move learned at [unlockLevel].
  DexSpeciesMoves({required this.unlockLevel, required this.moveId});

  /// The level required to learn the move.
  final int unlockLevel;

  /// The ID of the move.
  final int moveId;
}

/// A class representing a species evolution
class DexSpeciesEvolutions {
  /// Creates an evolution rule of a species.
  DexSpeciesEvolutions({required this.pokemonId, this.rules = const []});

  /// The ID of the species after evolution.
  final int pokemonId;

  /// The data.json rows that lead to [pokemonId]: one `species.evolutions`
  /// rule, or the `formChanges` rows of the form. Not stored: rebuilt at each
  /// import.
  final List<Map<String, dynamic>> rules;
}
