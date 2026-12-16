// The display choices that the user settings store.

import 'package:radicaldex/models/dex_species.dart';

/// Categories of the drawer, each shown as a list on the home screen.
enum DexCategories {
  pokedex,
  items,
  abilities,
  moves,
  natures,
  areas,
  trainers,
  codes,
  wonderEggPools,
  raidDens,
  battleSimulator,
  carePackages,
}

/// What the home screen shows for each category.
extension DexCategoryDisplay on DexCategories {
  /// Title of the app bar.
  String get title => switch (this) {
    DexCategories.pokedex => 'Pokédex',
    DexCategories.items => 'Items',
    DexCategories.natures => 'Natures',
    DexCategories.abilities => 'Abilities',
    DexCategories.moves => 'Moves',
    DexCategories.areas => 'Areas',
    DexCategories.trainers => 'Trainers',
    DexCategories.codes => 'Codes',
    DexCategories.raidDens => 'Raid Dens',
    DexCategories.battleSimulator => 'Battle Simulator',
    DexCategories.carePackages => 'Care Packages',
    DexCategories.wonderEggPools => 'Wonder Egg Pools',
  };

  /// Hint of the search field.
  String get searchHint => switch (this) {
    DexCategories.carePackages => 'Search by item or place',
    DexCategories.moves ||
    DexCategories.areas ||
    DexCategories.raidDens => 'Enter name...',
    _ => 'Enter name or number...',
  };

  /// Whether the category lists Pokémon, with sorting and type filters.
  bool get listsPokemon =>
      this == DexCategories.pokedex || this == DexCategories.wonderEggPools;
}

/// Sort criteria of the Pokédex list.
enum SortType {
  id,
  alphabet,
  total,
  hp,
  attack,
  defense,
  spAttack,
  spDefense,
  speed,
}

/// The base stat that a [SortType] sorts by, if any.
extension SortTypeStat on SortType {
  /// Short label of the sorted stat, shown on the tiles, or null when this
  /// sort is not by a stat.
  String? get statLabel => switch (this) {
    SortType.id || SortType.alphabet => null,
    SortType.total => 'TOTAL',
    SortType.hp => 'HP',
    SortType.attack => 'ATTACK',
    SortType.defense => 'DEFENSE',
    SortType.spAttack => 'SP. ATK',
    SortType.spDefense => 'SP. DEF',
    SortType.speed => 'SPEED',
  };

  /// The base stat of [species] that this sort uses, or null when this sort
  /// is not by a stat.
  int? statOf(DexSpecies species) {
    final stats = species.stats;
    return switch (this) {
      SortType.id || SortType.alphabet => null,
      SortType.total => stats.total,
      SortType.hp => stats.hp,
      SortType.attack => stats.atk,
      SortType.defense => stats.def,
      SortType.spAttack => stats.spA,
      SortType.spDefense => stats.spD,
      SortType.speed => stats.spe,
    };
  }
}

/// Sort order of the Pokédex list.
enum SortOrder { ascending, descending }

/// How the trainer page lays out its content.
enum TrainerPageLayout { list, compact }
