import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/acquisition_display.dart';
import 'package:radicaldex/services/game_rules.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/wonder_egg_pools.dart';

/// A code that gives a Pokémon, with its conditions and gift moves.
class PokemonCodeSource {
  /// Creates a code source.
  const PokemonCodeSource(this.code, this.conditions, {this.moves = const []});

  /// The code to enter.
  final String code;

  /// Conditions of this source, as short labels.
  final List<String> conditions;

  /// Names of the exclusive moves of the gift Pokémon.
  final List<String> moves;
}

/// How a species can be obtained outside of wild areas: codes, breeding, Wonder
/// Eggs.
class PokemonAcquisitions {
  /// Creates the acquisition helpers of [data] for [mode].
  PokemonAcquisitions(
    this.data, {
    GameMode mode = GameMode.normal,
    this.randomizer,
  }) : rules = GameRules(data, mode: mode);

  /// The catalog.
  final DexData data;

  /// The randomizers of the imported save, or `null`. Code gifts and
  /// roaming Pokémon then give the random species.
  final SaveRandomizer? randomizer;

  /// The species [row] gives, after the randomizer: its species and, for a
  /// generated reward, every species it can give.
  Set<int> _givenSpecies(Acquisition row) => {
    for (final id in [?row.speciesId, ...row.possibleSpeciesIds])
      randomizer?.speciesId(id) ?? id,
  };

  /// Game rules of the current modes.
  final GameRules rules;

  /// Returns the Mystery Gift and code rewards that can give the species [id],
  /// sorted by code.
  List<PokemonCodeSource> codesFor(int id) {
    final display = AcquisitionDisplay(data);
    final result = <String, PokemonCodeSource>{};
    for (final row in data.source.acquisitions) {
      final code = row.code;
      if (row.kind != AcquisitionKind.pokemon ||
          !const {'mysteryGift', 'codeReward'}.contains(row.method) ||
          code == null ||
          code.isEmpty ||
          !_givenSpecies(row).contains(id)) {
        continue;
      }
      for (final variant in rules.alternatives(row.availability)) {
        final conditions = display.conditions(row, variant);
        result['$code\u0000${conditions.join('\u0000')}'] = PokemonCodeSource(
          code,
          conditions,
          moves: display.giftMoves(row),
        );
      }
    }
    return result.values.toList()..sort((a, b) => a.code.compareTo(b.code));
  }

  /// Returns the species that can be bred to get [id]. Ditto is left out unless
  /// it is the only parent.
  List<DexSpecies> breedingParentsFor(int id) {
    final ids = data.source.encounterSpeciesIds(id);
    final parents = <int>{};
    for (final row in data.source.breeding) {
      final egg = row['speciesId'] as int?;
      // The egg is created with the random species of the baby.
      if (egg == null ||
          !ids.contains(randomizer?.speciesId(egg) ?? egg) ||
          rules.alternativesOf(row).isEmpty) {
        continue;
      }
      final choices = jsonInts(row['parentSpeciesIds']);
      // The exporter only lists Ditto when it is the only possible parent.
      parents.addAll(choices);
    }
    return [
      for (final parent in parents)
        if (data.species[parent] != null) data.species[parent]!,
    ];
  }

  /// Returns the Wonder Egg pools that can hatch [id].
  List<WonderEggPool> eggPoolsFor(int id) {
    final ids = data.source.encounterSpeciesIds(id);
    return [
      for (final pool in WonderEggPool.read(data))
        if (pool.speciesIds.any(
          (id) => ids.contains(randomizer?.speciesId(id) ?? id),
        ))
          pool,
    ];
  }

  /// Returns the message shown when [species] has no location: unavailable,
  /// roaming, breeding, form change, evolution, or no information.
  String emptyLocationMessage(DexSpecies species) {
    final source = data.source;
    final unavailable = source.unavailableSpecies.where(
      (r) => r['speciesId'] == species.id || r['speciesName'] == species.name,
    );
    if (unavailable.isNotEmpty) {
      return jsonStrings(unavailable.first['obtainableAs'])
              .contains('bossOpponent')
          ? 'Unavailable to obtain; encountered as a boss (except randomizer).'
          : 'Unavailable in this game.';
    }
    final roaming = source.acquisitions.where(
      (r) =>
          r.method == 'roaming' &&
          _givenSpecies(r).contains(species.id) &&
          rules.alternatives(r.availability).isNotEmpty,
    );
    if (roaming.isNotEmpty) {
      final regions = roaming.map((r) => r.roamingRegion).nonNulls.toSet();
      return regions.isEmpty
          ? 'Roaming Pokémon.'
          : 'Roams in ${regions.join(' / ')}.';
    }
    if (breedingParentsFor(species.id).isNotEmpty) {
      return 'Obtainable through breeding.';
    }
    if (source.formChanges.any(
      (r) =>
          r['speciesId'] != species.id &&
          jsonInts(r['formSpeciesIds']).contains(species.id) &&
          rules.alternativesOf(r).isNotEmpty,
    )) {
      return 'Obtainable by changing form.';
    }
    final ids = source.encounterSpeciesIds(species.id);
    final evolutions = <JsonMap>[
      for (final row in source.speciesRows)
        for (final e in jsonObjects(row['evolutions']))
          if (ids.contains(e['targetSpeciesId'])) e,
    ];
    if (evolutions.any((e) => rules.alternativesOf(e).isNotEmpty)) {
      return 'Obtainable through evolution.';
    }
    if (evolutions.isNotEmpty) return 'Evolution unavailable in this mode.';
    return 'No acquisition information provided.';
  }
}
