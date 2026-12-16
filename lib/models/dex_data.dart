import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/services/catalog_importer.dart';
import 'package:radicaldex/services/raid_catalog.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/models/dex_abilities.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/dex_caps.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/models/dex_moves.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/dex_sprites.dart';
import 'package:radicaldex/models/sprite_pack.dart';
import 'package:radicaldex/models/dex_trainers.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/models/stat.dart';

/// The entire Radical Red catalog: species, moves, items, areas, trainers and
/// assets, as consumed by the screens.
class DexData {
  /// Creates a catalog from its decoded collections.
  DexData({
    required this.species,
    required this.speciesNames,
    required this.moves,
    required this.tmMoves,
    required this.types,
    required this.abilities,
    required this.items,
    required this.areas,
    required this.trainers,
    required this.natures,
    required this.eggGroups,
    required this.splits,
    required this.caps,
    required this.sprites,
    required this.source,
    this.natureStats = const {},
    this.speciesPokedexIds = const {},
  });

  /// The validated data.json payload. The models above are views built from
  /// it.
  final CatalogSource source;

  /// The views built from this catalog, such as the move list of each mode.
  final views = CatalogViews();

  /// Catalog filtering never removes records used by encounters or other links.
  Iterable<DexSpecies> get catalogSpecies =>
      species.values.where((entry) => source.isSpeciesVisible(entry.id));

  /// Items shown in the item list, without hidden and placeholder entries.
  Iterable<DexItems> get catalogItems =>
      items.values.where((entry) => source.isItemVisible(entry.id));

  /// The list of species.
  final Map<int, DexSpecies> species;

  /// The list of species names.
  final Map<int, String> speciesNames;

  /// The list of moves.
  final Map<int, DexMoves> moves;

  /// The list of TM moves.
  final Map<int, int> tmMoves;

  /// The list of types.
  final Map<int, DexTypes> types;

  /// The list of abilities.
  final Map<int, DexAbilities> abilities;

  /// The list of items.
  final Map<int, DexItems> items;

  /// The list of areas.
  final List<DexAreas> areas;

  /// The list of trainers.
  final List<DexTrainers> trainers;

  /// The list of natures.
  final List<String> natures;

  /// The list of egg groups.
  final List<String> eggGroups;

  /// The list of move categories.
  final List<String> splits;

  /// The list of level caps.
  final List<DexCaps> caps;

  /// Returns the level cap with the ID [id], such as the one stored in the
  /// settings, or the first cap when the catalog has none with this ID.
  /// Returns `null` when the catalog has no caps.
  DexCaps? capOrFirst(int id) =>
      caps.where((cap) => cap.id == id).firstOrNull ?? caps.firstOrNull;

  /// The list of species sprites.
  final Map<String, DexSprites> sprites;

  /// Signed modifiers in ROM order: Attack, Defense, Speed, Sp. Atk, Sp. Def.
  final Map<int, List<int>> natureStats;

  /// National Pokédex number of each species ID.
  final Map<int, int> speciesPokedexIds;

  /// Returns the raised and lowered stat labels of the nature [id].
  ///
  /// A neutral stat is shown as `-`.
  List<String> natureStatLabels(int id) {
    // The modifiers skip HP, the first stat.
    final row = natureStats[id] ?? const [];
    final up = row.indexOf(1);
    final down = row.indexOf(-1);
    return [
      up < 0 ? '-' : Stat.values[up + 1].label,
      down < 0 ? '-' : Stat.values[down + 1].label,
    ];
  }

  /// Get species in area by id, preserving area and encounter order.
  ///
  /// With the [randomizer] of an imported save, wild and fixed Pokémon are
  /// matched by the species the game gives instead. Raids are unchanged.
  Map<DexAreasType, List<DexAreaSpecies>> whereToFindSpecies(
    int id, {
    SaveRandomizer? randomizer,
  }) {
    final ids = source.encounterSpeciesIds(id);

    List<DexAreaSpecies> locations<T>(
      Iterable<T> Function(DexAreas) matches,
      DexAreaSpecies Function(DexAreas, List<T>) location,
    ) {
      final result = <DexAreaSpecies>[];
      for (final area in areas) {
        List<T>? candidates;
        for (final match in matches(area)) {
          (candidates ??= []).add(match);
        }
        if (candidates != null) result.add(location(area, candidates));
      }
      return result;
    }

    List<DexAreaSpecies> wild(List<DexAreaWilds> Function(DexAreas) groups) =>
        locations<DexAreaWildPokemons>(
          (area) => groups(area)
              .expand((group) => group.pokemons)
              .where(
                (pokemon) => ids.contains(
                  randomizer?.speciesId(pokemon.species) ?? pokemon.species,
                ),
              ),
          (area, rows) => DexAreaSpecies(
            areaName: area.name,
            areaId: area.id,
            pokemons: rows,
          ),
        );

    DexAreaSpecies fixedLocation(DexAreas area, List<int> rows) =>
        DexAreaSpecies(areaName: area.name, areaId: area.id, pokemonIds: rows);

    List<DexAreaSpecies> fixed(
      List<DexAreaPokemons> Function(DexAreas) groups,
    ) => locations<int>(
      (area) =>
          groups(area)
              .expand((group) => group.pokemonIds)
              .map((species) => randomizer?.speciesId(species) ?? species)
              .where(ids.contains),
      fixedLocation,
    );

    List<DexAreaSpecies> raids(int stars) {
      final bosses = <String, List<int>>{
        for (final den in RaidCatalog.fromData(this).entries)
          if (den.stars == stars)
            den.areaId: [for (final boss in den.bosses) boss.species.id],
      };
      return locations<int>(
        (area) => (bosses[area.id] ?? const []).where(ids.contains),
        fixedLocation,
      );
    }

    return {
      for (final method in DexAreasType.wild)
        method: wild((area) => area.wildOf(method)),
      for (final kind in DexAreasType.fixed)
        kind: fixed((area) => area.fixedOf(kind)),
      for (final (index, type) in DexAreasType.raids.indexed)
        type: raids(index + 1),
    };
  }

  /// Returns every place where the item [id] can be obtained, grouped by kind
  /// of location.
  ///
  /// The result depends on the game [mode].
  Map<DexAreasType, List<DexAreaItem>> whereToFindItems(
    int id, {
    GameMode mode = GameMode.normal,
  }) => CatalogImporter.itemLocations(this, id, mode: mode);

  /// Validates the decoded data.json [json] and its [sprites], and builds
  /// the catalog.
  ///
  /// Throws a [FormatException] if they are not a valid catalog.
  factory DexData.fromJson(Map<String, dynamic> json, SpritePack sprites) =>
      CatalogImporter.read(json, sprites);
}

/// Locations of a species in one area.
class DexAreaSpecies {
  /// Creates the locations of a species in an area.
  DexAreaSpecies({
    required this.areaName,
    this.areaId,
    this.pokemons,
    this.pokemonIds,
  });

  /// The display name of the area.
  final String areaName;

  /// The catalog ID of the area, if known.
  final String? areaId;

  /// The matching wild encounters, with their rates and levels.
  final List<DexAreaWildPokemons>? pokemons;

  /// The fixed encounters (gifts, trades, static Pokémon) matching the species.
  final List<int>? pokemonIds;

  /// Returns the total encounter probability in the area, such as `25%`.
  ///
  /// Returns `null` when there are no wild encounters or any rate is unknown.
  String? get probabilityLabel {
    if (pokemons == null || pokemons!.isEmpty) return null;
    final rates = pokemons!
        .map((pokemon) => pokemon.probabilityPercent)
        .toList();
    if (rates.any((rate) => rate == null)) return null;
    return '${rates.fold<int>(0, (sum, rate) => sum + rate!)}%';
  }
}

/// A place where an item can be obtained.
class DexAreaItem {
  /// Creates an item location.
  DexAreaItem({
    required this.areaName,
    this.rate = 100,
    this.species,
    this.areaId,
    this.method,
    this.code,
    this.currency,
  });

  /// The display name of the location.
  final String areaName;

  /// The catalog area ID, the acquisition method, the cheat code and the shop
  /// currency of the location, when they apply.
  final String? areaId, method, code, currency;

  /// The drop or encounter rate, in percent.
  final int rate;

  /// The species that holds or drops the item, if any.
  final int? species;
}
