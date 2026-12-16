import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/game_rules.dart';
import 'package:radicaldex/models/dex_abilities.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';

/// One displayed name, referencing the shared ROM ability without copying it.
class AbilityEntry {
  /// Creates the entry of the name at [nameIndex] of [ability].
  const AbilityEntry({required this.ability, required this.nameIndex});

  /// The shared ROM ability.
  final DexAbilities ability;

  /// Index of the displayed name in [DexAbilities.names].
  final int nameIndex;

  /// The ROM ability ID.
  int get abilityId => ability.id;

  /// The displayed name.
  String get name => ability.names[nameIndex];

  /// The ability description.
  String get description => ability.description;

  /// Unique key of this entry: ability ID and name index.
  (int, int) get key => (abilityId, nameIndex);
}

/// Species that have an ability, split by normal and hidden slot.
class AbilityPokemon {
  /// Creates the species lists of an ability.
  const AbilityPokemon({required this.normal, required this.hidden});

  /// Species with the ability in a normal slot, sorted by Pokédex number.
  final List<DexSpecies> normal;

  /// Species with the ability as hidden ability, sorted by Pokédex number.
  final List<DexSpecies> hidden;

  /// Whether no species has the ability.
  bool get isEmpty => normal.isEmpty && hidden.isEmpty;
}

/// Searchable list of ability names, built in memory from the catalog.
class AbilityCatalog {
  static const _view = ViewKey<AbilityCatalog>('abilities');

  AbilityCatalog._(this.data, this.mode, this.randomizer) {
    final entries = <AbilityEntry>[
      for (final ability in data.abilities.values)
        for (var index = 0; index < ability.names.length; index++)
          AbilityEntry(ability: ability, nameIndex: index),
    ]..sort((a, b) => a.name.compareTo(b.name));
    this.entries = List.unmodifiable(entries);
    _entriesByKey = {for (final entry in entries) entry.key: entry};

    final normal = <(int, int), Map<int, DexSpecies>>{};
    final hidden = <(int, int), Map<int, DexSpecies>>{};
    for (final species in data.species.values) {
      final references = referencesFor(species);
      for (var slot = 0; slot < references.length; slot++) {
        final ability = references[slot];
        final key = (ability.abilityId, ability.abilityNameIndex);
        if (!_entriesByKey.containsKey(key)) continue;
        final index = slot == 0 ? hidden : normal;
        (index[key] ??= {})[species.id] = species;
      }
    }

    List<DexSpecies> sorted(Map<int, DexSpecies>? species) {
      final result = species?.values.toList() ?? <DexSpecies>[];
      result.sort((a, b) {
        final order = a.dexID.compareTo(b.dexID);
        return order != 0 ? order : a.id.compareTo(b.id);
      });
      return List.unmodifiable(result);
    }

    _pokemonByKey = {
      for (final entry in entries)
        entry.key: AbilityPokemon(
          normal: sorted(normal[entry.key]),
          hidden: sorted(hidden[entry.key]),
        ),
    };
  }

  /// Returns the cached catalog of [data] for the given mode, building it on
  /// first use.
  factory AbilityCatalog.fromData(
    DexData data, {
    GameMode mode = GameMode.normal,
  }) {
    final randomizer = SaveRandomizer.current(data);
    return data.views.of(
      _view,
      () => AbilityCatalog._(data, mode, randomizer),
      (mode, randomizer?.signature),
    );
  }

  /// The catalog the index is built from.
  final DexData data;

  /// The game mode whose ability changes apply.
  final GameMode mode;

  /// The randomizers of the imported save, applied before the mode's
  /// changes, or `null`.
  final SaveRandomizer? randomizer;
  late final _rules = GameRules(data, mode: mode);
  final _references = <int, List<DexSpeciesAbilities>>{};

  /// Returns the three ability references of [species] (hidden, first, second)
  /// after the mode's ability changes.
  List<DexSpeciesAbilities> referencesFor(DexSpecies species) =>
      _references.putIfAbsent(
        species.id,
        () => List.unmodifiable([
          for (final ability in species.abilities)
            _reference(species.id, ability),
        ]),
      );

  DexSpeciesAbilities _reference(int speciesId, DexSpeciesAbilities original) {
    if (original.abilityId == 0) return original;
    final random =
        randomizer?.abilityId(original.abilityId, speciesId) ??
        original.abilityId;
    final id = _rules.abilityId(speciesId, random);
    return id == original.abilityId
        ? original
        : DexSpeciesAbilities(
            abilityId: id,
            abilityNameIndex: SaveRandomizer.nameIndex(data, speciesId, id),
          );
  }

  /// Every ability name, sorted alphabetically.
  late final List<AbilityEntry> entries;
  late final Map<(int, int), AbilityEntry> _entriesByKey;
  late final Map<(int, int), AbilityPokemon> _pokemonByKey;

  /// Returns the entry of an ability name, or `null` when unknown.
  AbilityEntry? entry(int abilityId, int nameIndex) =>
      _entriesByKey[(abilityId, nameIndex)];

  /// Returns the species that have the ability of [entry].
  AbilityPokemon pokemonFor(AbilityEntry entry) => _pokemonByKey[entry.key]!;

  /// Returns the entries whose name contains [query], case-insensitive. An
  /// empty query returns every entry.
  List<AbilityEntry> search(String? query) {
    final name = (query ?? '').trim().toLowerCase();
    if (name.isEmpty) return entries;
    return entries
        .where((entry) => entry.name.toLowerCase().contains(name))
        .toList();
  }
}
