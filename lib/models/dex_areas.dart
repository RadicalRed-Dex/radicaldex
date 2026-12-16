import 'dart:typed_data';

/// Kind of location list in which a species or an item can be found.
enum DexAreasType {
  trainers,
  wildDay,
  wildNight,
  wildSurf,
  wildOldRod,
  wildGoodRod,
  wildSuperRod,
  wildSmash,
  raid1,
  raid2,
  raid3,
  raid4,
  raid5,
  raid6,
  fixedOverworld,
  fixedGift,
  fixedRoaming,
  fixedTrade,
  itemStandard,
  itemHidden,
  itemCheats,
  itemShop,
  tutors,

  // items
  onPokemon;

  /// The wild encounter methods, in display order.
  static const wild = [
    wildDay,
    wildNight,
    wildSurf,
    wildOldRod,
    wildGoodRod,
    wildSuperRod,
    wildSmash,
  ];

  /// The fixed Pokémon kinds.
  static const fixed = [fixedOverworld, fixedGift, fixedRoaming, fixedTrade];

  /// The raid tables of each star count, from 1 to 6.
  static const raids = [raid1, raid2, raid3, raid4, raid5, raid6];
}

/// A class representing an area
class DexAreas {
  /// Creates an area.
  DexAreas({
    required this.id,
    required this.name,
    required this.trainers,
    required this.tutors,
    this.wild = const {},
    this.fixed = const {},
    this.tutorSprites = const {},
  });

  /// The stable area ID from data.json.
  final String id;

  /// The name of the area
  final String name;

  /// The list of trainers present in the area.
  final List<DexAreaTrainers> trainers;

  /// The encounter tables of each wild method of [DexAreasType.wild]. A
  /// method with no table has no key.
  final Map<DexAreasType, List<DexAreaWilds>> wild;

  /// The fixed Pokémon of each kind of [DexAreasType.fixed]: overworld,
  /// gift, roaming and trade. A kind with no Pokémon has no key.
  final Map<DexAreasType, List<DexAreaPokemons>> fixed;

  /// Returns the encounter tables of the wild [method].
  List<DexAreaWilds> wildOf(DexAreasType method) => wild[method] ?? const [];

  /// Returns the fixed Pokémon of [kind].
  List<DexAreaPokemons> fixedOf(DexAreasType kind) => fixed[kind] ?? const [];

  /// The list of abilities that can be learned from a trainer in the area.
  final List<DexAreaTutorMoves> tutors;

  /// NPC portraits by tutor-table index, independently of Pokemon sprites.
  final Map<int, List<Uint8List>> tutorSprites;
}

/// A class representing a trainer in area
class DexAreaTrainers {
  /// Creates the trainers of an area available from level cap [cap].
  DexAreaTrainers({required this.cap, required this.trainerIds});

  /// The level cap before this trainer becomes available.
  final int cap;

  /// The list of trainer IDs available in the area.
  final List<int> trainerIds;
}

/// A class representing the list of species that can be found in the area
class DexAreaWilds {
  /// Creates the wild encounters of one encounter table.
  DexAreaWilds({required this.pokemons});

  /// The list of species that can be found.
  final List<DexAreaWildPokemons> pokemons;
}

/// A class representing a species found in the area
class DexAreaWildPokemons {
  /// Creates a wild encounter of [species] at the [minLevel] to [maxLevel]
  /// range.
  DexAreaWildPokemons({
    required this.species,
    required this.minLevel,
    required this.maxLevel,
    this.probabilityPercent,
  });

  /// Encounter probability in percent, or `null` when unknown.
  final int? probabilityPercent;

  /// The ID of the species encountered.
  final int species;

  /// The minimum level this species can be encountered at.
  final int minLevel;

  /// The maximum level this species can be encountered at.
  final int maxLevel;
}

/// A class representing the list of fixed method encounter in an area
class DexAreaPokemons {
  /// Creates the fixed species of an area available from level cap [cap].
  DexAreaPokemons({required this.cap, required this.pokemonIds});

  /// The level cap before these species are available.
  final int cap;

  /// The list of species that can be found with this type of encounter.
  final List<int> pokemonIds;
}

/// A class representing the list of moves learnable by a tutor in the area.
class DexAreaTutorMoves {
  /// Creates the tutor moves of an area available from level cap [cap].
  DexAreaTutorMoves({required this.cap, required this.tutorMoveIds});

  /// The level cap before these tutors are available.
  final int cap;

  /// The list of tutor movements that can be learned in the area.
  final List<int> tutorMoveIds;
}
