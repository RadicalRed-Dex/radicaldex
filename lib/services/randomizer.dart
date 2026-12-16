import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/save_pokemon.dart';
import 'package:radicaldex/services/imported_save.dart';
import 'package:radicaldex/services/save_file.dart';

/// The randomizers of an imported save, reproduced from the game's code.
///
/// The tables come from the `randomizer` section of data.json. The seed is
/// `max(1, Secret ID << 16 | Trainer ID)`. The formulas were checked against
/// real saves: species with the caught Pokémon of a randomized game,
/// abilities and level-up moves against the summary screen.
class SaveRandomizer {
  SaveRandomizer._(JsonMap tables, this._save, this.seed)
    : _tables = tables,
      _flags = tables['flags'] as JsonMap;

  static (JsonMap, RadicalRedSave, SaveRandomizer?)? _cache;

  /// Returns the randomizers of [save], or `null` when none is on or the
  /// catalog has no randomizer tables.
  ///
  /// The result is kept for the last tables and save, so that callers on
  /// every screen share its precomputed pools.
  static SaveRandomizer? of(DexData data, RadicalRedSave save) {
    final tables = data.source.json['randomizer'];
    if (tables is! JsonMap) return null;
    if (_cache case (final t, final s, final cached)
        when identical(t, tables) && identical(s, save)) {
      return cached;
    }
    final summary = save.summary;
    final seed = summary.fullTrainerId == 0 ? 1 : summary.fullTrainerId;
    final result = summary.randomizers.isEmpty
        ? null
        : SaveRandomizer._(tables, save, seed);
    _cache = (tables, save, result);
    return result;
  }

  /// The randomizers of the imported save, when the user applies them to
  /// the catalog, or `null`.
  static SaveRandomizer? current(DexData data) {
    if (!ImportedSave.applyRandomizers) return null;
    final save = ImportedSave.load();
    return save == null ? null : of(data, save);
  }

  /// Identifies the randomized data, for the caches of catalog views: two
  /// randomizers with the same signature give the same results.
  late final Object signature = (
    seed,
    _speciesPoolKey,
    _speciesAndAbilityDisabled,
    learnset,
    ability,
    _restricted,
  );

  final JsonMap _tables;
  final JsonMap _flags;
  final RadicalRedSave _save;

  /// The seed of every randomizer.
  final int seed;

  // The save does not change, so every flag and pool below is read once.

  bool _flag(String key) => _save.isFlagSet(_flags[key] as int);

  bool _anySet(String key) => jsonInts(_flags[key]).any(_save.isFlagSet);

  /// Whether every randomizer is paused (flag 0x930).
  late final bool _paused = _anySet('disabled');

  late final bool _speciesAndAbilityDisabled = _anySet(
    'speciesAndAbilityDisabled',
  );

  /// Whether the scaled species randomizer is on.
  late final bool scaledSpecies = _flag('scaledSpecies') && !_paused;

  /// Whether the species randomizer (scaled or not) is on.
  late final bool species = (scaledSpecies || _flag('species')) && !_paused;

  /// Whether the level-up move randomizer is on.
  late final bool learnset = _flag('learnset') && !_paused;

  /// Whether the ability randomizer is on.
  late final bool ability = _flag('ability') && !_paused;

  /// Whether the Hardcore or Restricted tables apply.
  bool get _restricted {
    final summary = _save.summary;
    return summary.hardcore || summary.restricted;
  }

  /// The key of the species pool used now in the randomizer tables, or
  /// `null` when species are not randomized. The scaled randomizer picks
  /// the pool from the progression flags.
  late final String? _speciesPoolKey = () {
    if (!species || _anySet('speciesDisabled')) return null;
    if (scaledSpecies) {
      for (final step in jsonObjects(_tables['species']['scaledOrder'])) {
        final flag = step['flag'] as int?;
        if (flag == null || _save.isFlagSet(flag)) {
          return step['pool'] as String;
        }
      }
    }
    return _tables['species']['speciesRandomizerPool'] as String;
  }();

  /// The species pool used now, or `null` when species are not randomized.
  late final List<int>? speciesPool = switch (_speciesPoolKey) {
    final String key => jsonInts(_tables['species']['pools'][key]),
    null => null,
  };

  late final int _maxSpeciesId = _tables['species']['maxSpeciesId'] as int;

  late final int _fallbackSpeciesId =
      _tables['species']['fallbackSpeciesId'] as int;

  late final Set<int> _unchangedMoveIds = jsonInts(
    _tables['moves']['unchangedMoveIds'],
  ).toSet();

  late final List<int> _movePool = jsonInts(
    _tables['moves'][_restricted ? 'restricted' : 'normal'],
  );

  late final List<int> _abilityPool = jsonInts(
    _tables['abilities'][_restricted ? 'restricted' : 'normal'],
  );

  late final Set<int> _bossClassIds = jsonInts(_tables['bossTrainerClassIds'])
      .toSet();

  late final Set<int> _hardcoreBossIds = jsonInts(
    _tables['hardcoreBossTrainerIds'],
  ).toSet();

  /// The species met or received instead of [speciesId]: wild, gift,
  /// static, trade, roaming, egg, code and raid Pokémon, and the teams of
  /// trainers who are not bosses. Boss trainers keep their species.
  ///
  /// The game randomizes every Pokémon it creates (its `CreateBoxMon` is
  /// replaced by `0x09078512`). Checked in game for wild Pokémon, raids,
  /// trainers and the starters. No gift script turns the randomizer off:
  /// the flag set before the Eevee of the Route 5 Daycare, 0x104C, is only
  /// its "received" flag, which no code reads.
  int speciesId(int speciesId, {bool boss = false}) {
    final pool = speciesPool;
    if (pool == null ||
        boss ||
        _speciesAndAbilityDisabled ||
        speciesId < 1 ||
        speciesId > _maxSpeciesId) {
      return speciesId;
    }
    final result = pool[(seed * speciesId & 0xFFFFFFFF) % pool.length];
    return result < 1 || result > _maxSpeciesId ? _fallbackSpeciesId : result;
  }

  /// Trainers whose battle script turns the randomizer off: Lass Anne
  /// (flag 0x104E, `0x0905B7B5`) and Gentleman Komodo (flag 0x104B,
  /// `0x090542AA`).
  static const _scriptKeptTrainerIds = {4, 5};

  /// Whether the game keeps the species and abilities of the team of
  /// trainer [trainerId] of class [classId]: boss classes always, in
  /// Hardcore the bosses of the Hardcore list (routine 0x0907797C), and the
  /// trainers whose script turns the randomizer off.
  bool isBossTrainer(int trainerId, int? classId) =>
      _bossClassIds.contains(classId) ||
      _scriptKeptTrainerIds.contains(trainerId) ||
      (_save.summary.hardcore && _hardcoreBossIds.contains(trainerId));

  /// The move learned instead of [moveId] by [speciesId] at a level-up.
  int moveId(int moveId, int speciesId) {
    if (!learnset || _unchangedMoveIds.contains(moveId)) return moveId;
    final pool = _movePool;
    return pool[(moveId * speciesId * seed & 0xFFFFFFFF) % pool.length];
  }

  /// The ability that replaces [abilityId] for [speciesId]. Applies to the
  /// player's Pokémon and to those of trainers who are not bosses.
  int abilityId(int abilityId, int speciesId, {bool boss = false}) {
    if (!ability || boss || _speciesAndAbilityDisabled) return abilityId;
    final pool = _abilityPool;
    final n = pool.length;
    final high = (seed >> 16) % 255;
    var v = (speciesId + abilityId + (seed & 0xFFFF) % n) & 0xFFFF;
    if (v >= n) v = (v - n + 2) & 0xFFFF;
    return pool[(v ^ high) % n];
  }

  /// The ability of one of the player's Pokémon, as the summary screen
  /// shows it: the ability of its slot, randomized, then the Hardcore and
  /// Restricted replacements. Returns the ability ID and its name index.
  static ({int abilityId, int nameIndex})? pokemonAbility(
    DexData data,
    RadicalRedSave save,
    SavePokemon pokemon,
  ) {
    final species = data.species[pokemon.speciesId];
    if (species == null || pokemon.isEgg) return null;
    int slotAbility(int slot) =>
        slot < species.abilities.length ? species.abilities[slot].abilityId : 0;
    var slot = pokemon.abilitySlot;
    if (slotAbility(slot) == 0) slot = 1;
    var id = slotAbility(slot);
    if (id == 0) return null;
    id = of(data, save)?.abilityId(id, pokemon.speciesId) ?? id;
    final summary = save.summary;
    if ((summary.hardcore || summary.restricted) &&
        pokemon.originalTrainerId == summary.fullTrainerId) {
      final rules = data.source.abilityRules;
      id =
          (rules['speciesOverrides']['${pokemon.speciesId}']?['$id'] ??
                  rules['replacements']['$id'] ??
                  id)
              as int;
    }
    return (abilityId: id, nameIndex: nameIndex(data, pokemon.speciesId, id));
  }

  /// The name index of [abilityId] for [speciesId]: the index the species
  /// uses when it has this ability, otherwise the first name.
  static int nameIndex(DexData data, int speciesId, int abilityId) {
    final names = data.abilities[abilityId]?.names.length ?? 1;
    for (final entry
        in data.species[speciesId]?.abilities ??
            const <DexSpeciesAbilities>[]) {
      if (entry.abilityId == abilityId && entry.abilityNameIndex < names) {
        return entry.abilityNameIndex;
      }
    }
    return 0;
  }
}
