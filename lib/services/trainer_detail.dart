import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/models/dex_moves.dart';
import 'package:radicaldex/models/dex_pokemons.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/ability_catalog.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/trainer_dex.dart';
import 'package:radicaldex/models/stat.dart';

/// A team choice on the trainer page, with its battle in each mode.
class TrainerFight {
  /// Creates a fight with its button [label].
  TrainerFight(this.label);

  /// Label of the team button, such as "Rematch 1" or "Team 2".
  String label;

  /// The battle of this fight, keyed by whether it is the Hardcore variant.
  final modes = <bool, TrainerDexEntry>{};

  /// The battle of the first mode found.
  TrainerDexEntry get entry => modes.values.first;

  /// Returns the battle for the given mode, or [entry] when the mode has no
  /// specific battle.
  TrainerDexEntry forMode(bool hardcore) => modes[hardcore] ?? entry;
}

/// Uses the same battle branches as Areas and the Trainers Dex. A mode switch
/// selects the matching battle again, including its effects and partner.
class TrainerDetailCatalog {
  /// Collects every team that can be fought instead of [seed]: rematches,
  /// random teams, starter-based teams and training variants.
  ///
  /// Labels are made unique, and the fights are sorted by random-team order
  /// when it applies.
  TrainerDetailCatalog(this.data, this.seed, {required GameMode mode}) {
    final catalog = AreaTrainerCatalog(
      data,
      randomizer: SaveRandomizer.current(data),
    );
    final byKey = <(Object, int), TrainerFight>{};
    final seedKey = _fightKey(seed.battle);
    final order = data.source.trainerDexEntries;
    final area = data.areas.where((a) => areaKey(a) == seed.areaId).firstOrNull;

    final hardcore = mode.isHardcore;
    for (final variant in [false, true]) {
      final variantMode = GameMode.of(
        hardcore: variant,
        minimalGrinding: mode.isMinimalGrinding,
      );
      final options = TrainerDexCatalog.entriesForArea(
        data,
        seed.areaId,
        mode: variantMode,
      );
      final matching = options.where(_related).toList();
      if (area != null &&
          !matching.any((entry) => _fightKey(entry.battle) == seedKey)) {
        // Areas can open a battle which has no navigation record in the Dex.
        for (final group in catalog.groupsForArea(area, mode: variantMode)) {
          for (final battle in group.battles) {
            final entry = _areaEntry(area, group, battle, order);
            if (_related(entry) &&
                !matching.any(
                  (existing) =>
                      _fightKey(existing.battle) == _fightKey(battle) &&
                      _teamKey(existing.battle) == _teamKey(battle),
                )) {
              matching.add(entry);
            }
          }
        }
      }
      final counts = <Object, int>{};
      for (final entry in matching) {
        final key = _fightKey(entry.battle);
        final occurrence = counts.update(
          key,
          (index) => index + 1,
          ifAbsent: () => 0,
        );
        final fight = byKey.putIfAbsent((
          key,
          occurrence,
        ), () => TrainerFight(_label(entry.battle)));
        fight.modes[variant] = entry;
        if (variant == hardcore &&
            key == seedKey &&
            _teamKey(entry.battle) == _teamKey(seed.battle)) {
          initial = fight;
        }
      }
    }

    if (initial == null) {
      final matching = byKey.values.where(
        (fight) => _fightKey(fight.entry.battle) == seedKey,
      );
      initial = matching.firstOrNull;
      if (initial == null || !initial!.modes.containsKey(hardcore)) {
        final fight = initial ?? TrainerFight(_label(seed.battle));
        fight.modes[hardcore] = seed;
        if (initial == null) byKey[(seedKey, 0)] = fight;
        initial = fight;
      }
    }

    fights = byKey.values.toList();
    final battle = seed.battle;
    final randomIds = battle.randomTrainerIds;
    if (randomIds.isNotEmpty) {
      fights.sort(
        (left, right) => randomIds
            .indexOf(left.entry.battle.trainers.first.id)
            .compareTo(randomIds.indexOf(right.entry.battle.trainers.first.id)),
      );
    }
    final labels = <String, int>{};
    for (final fight in fights) {
      labels.update(fight.label, (count) => count + 1, ifAbsent: () => 1);
    }
    for (final (index, fight) in fights.indexed) {
      if (fight.label.isEmpty || labels[fight.label]! > 1) {
        fight.label = 'Team ${index + 1}';
      }
    }
    selectionLabel = randomIds.isNotEmpty
        ? 'Random team'
        : battle.starterTypeIds.isNotEmpty
        ? 'Your starter'
        : battle.activity != null
        ? 'Training'
        : fights.any((fight) => (fight.entry.battle.rematchIndex ?? 0) > 0)
        ? 'Battle'
        : 'Team';
  }

  /// The catalog.
  final DexData data;

  /// The battle the page was opened on.
  final TrainerDexEntry seed;

  /// The fights to choose from.
  late final List<TrainerFight> fights;

  /// Title of the team selector, such as "Random team" or "Your starter".
  late final String selectionLabel;

  /// The fight selected when the page opens.
  TrainerFight? initial;

  /// Returns the key that identifies [area] in Trainer Dex entries: its
  /// catalog ID.
  static String areaKey(DexAreas area) => area.id;

  /// Returns the entry of the battle [battleId] of [area] in [mode], as the
  /// area page lists it, or `null` when it does not exist, for example in
  /// another mode.
  static TrainerDexEntry? findAreaBattle(
    DexData data,
    DexAreas area,
    String battleId, {
    required GameMode mode,
  }) {
    final trainers = AreaTrainerCatalog(
      data,
      randomizer: SaveRandomizer.current(data),
    );
    for (final group in trainers.groupsForArea(area, mode: mode)) {
      for (final battle in group.battles) {
        if (battle.id == battleId) return forArea(data, area, group, battle);
      }
    }
    return null;
  }

  /// Builds the Trainer Dex entry of [battle] in [area], so that the trainer
  /// page can be opened from an area.
  static TrainerDexEntry forArea(
    DexData data,
    DexAreas area,
    AreaTrainerGroup group,
    AreaTrainerBattle battle,
  ) {
    return _areaEntry(area, group, battle, data.source.trainerDexEntries);
  }

  static TrainerDexEntry _areaEntry(
    DexAreas area,
    AreaTrainerGroup group,
    AreaTrainerBattle battle,
    List<JsonMap> order,
  ) {
    final key = areaKey(area);
    final metadata = order
        .where(
          (r) =>
              r['areaId'] == key && r['trainerId'] == battle.trainers.first.id,
        )
        .firstOrNull;
    return TrainerDexEntry(
      id: battle.id,
      areaId: key,
      areaName: area.name,
      stageId: metadata?['stageId'] as int? ?? group.cap,
      classification:
          metadata?['classification'] as String? ??
          (group.conditions.contains('Puzzle challenge')
              ? 'puzzle'
              : 'standard'),
      battle: battle,
      conditions: group.conditions,
    );
  }

  /// The fight of [battle]: same record, rematch, phase, starter types,
  /// activity and opponents.
  static Object _fightKey(AreaTrainerBattle battle) => (
    battle.recordId ?? battle.id,
    battle.rematchIndex,
    battle.encounterPhase,
    (battle.starterTypeIds.toSet().toList()..sort()).join(','),
    battle.activity?['kind'],
    battle.trainers.where((t) => !t.isPartner).map((t) => t.id).join(','),
  );

  /// The teams of every round of [battle].
  static String _teamKey(AreaTrainerBattle battle) => [
    for (final round in battle.sequence)
      for (final trainer in round.trainers) trainer.teamSignature,
  ].join('\n');

  bool _related(TrainerDexEntry entry) {
    final a = seed.battle, b = entry.battle;
    if (a.recordId != null && a.recordId == b.recordId) return true;
    if (a.recordId == null && a.id == b.id) return true;
    if (a.randomTrainerIds.isNotEmpty &&
        b.randomTrainerIds.isNotEmpty &&
        a.randomTrainerIds.toSet().containsAll(b.randomTrainerIds) &&
        b.randomTrainerIds.toSet().containsAll(a.randomTrainerIds)) {
      return true;
    }

    final ai = a.trainers.first, bi = b.trainers.first;
    if (ai.id == bi.id && a.activity != null && b.activity != null) return true;
    if (ai.name != bi.name ||
        a.sequence.length != 1 ||
        b.sequence.length != 1) {
      return false;
    }
    if (a.starterTypeIds.isNotEmpty || b.starterTypeIds.isNotEmpty) {
      return a.starterTypeIds.isNotEmpty &&
          b.starterTypeIds.isNotEmpty &&
          a.encounterPhase == b.encounterPhase &&
          seed.stageId == entry.stageId;
    }
    final hasRematch = (a.rematchIndex ?? 0) > 0 || (b.rematchIndex ?? 0) > 0;
    // A rematch record normally names the original trainer. Gym rematches can
    // instead have their own record and trainer ID, but keep the Leader class.
    return hasRematch &&
        a.trainers.length == 1 &&
        b.trainers.length == 1 &&
        (a.sourceTrainerId == b.sourceTrainerId ||
            ai.id == bi.id ||
            ai.className == 'Leader');
  }

  String _label(AreaTrainerBattle battle) {
    if (battle.randomTrainerIds.isNotEmpty) return '';
    if (battle.starterTypeIds.isNotEmpty) {
      return battle.starterTypeIds
          .toSet()
          .map((id) => data.types[id]?.name)
          .whereType<String>()
          .join(' / ');
    }
    final activity = battle.activity;
    if (activity?['kind'] == 'experienceTraining') return 'EXP';
    if (activity?['kind'] == 'evTraining') {
      return '${trainerTrainingStat(activity?['stat'])} EV';
    }
    final rematch = battle.rematchIndex ?? 0;
    return rematch > 0 ? 'Rematch $rematch' : 'First battle';
  }
}

/// Returns the display name of a catalog stat name, such as "Sp. Atk" for
/// `specialAttack`.
String trainerTrainingStat(Object? stat) => Stat.byKey(stat)?.label ?? 'Stat';

/// Returns the description lines of a battle [round]: format, partner, battle
/// effects and training activity.
///
/// [sequence] adds "Back to Back" for battles fought in a row. Duplicate lines
/// are removed.
List<String> trainerBattleLines(
  DexData data,
  AreaTrainerBattle round, {
  required bool sequence,
}) {
  final partner = round.trainers
      .where((trainer) => trainer.isPartner)
      .firstOrNull;
  final activity = round.activity;
  final price = activity?['price'] as int?;
  final lines = <String>[
    if (sequence) 'Back to Back',
    if (round.format == 'double')
      if (partner == null)
        'Double Battle'
      else
        'Double Battle with ${partner.name.replaceFirst(RegExp(r'^Champion '), '')}',
    ...areaBattleEffectLabels(
      data,
      round.rules,
      trainers: round.trainers,
    ).expand((line) => line.split(';').map((part) => part.trim())),
    if (activity?['kind'] == 'evTraining' && price != null)
      '${trainerTrainingStat(activity?['stat'])} EV Training · ${areaTrainerMoney(price)}',
    if (activity?['kind'] == 'experienceTraining' && price != null)
      'EXP Training · ${areaTrainerMoney(price)}',
    if (activity?['kind'] == 'metronomeGambling')
      'Metronome only · ${jsonInts(activity?['stakes']).map(areaTrainerMoney).join(' / ')}',
  ];
  return lines.toSet().toList(growable: false);
}

/// Display data of a trainer's Pokémon for the trainer page: level, stats,
/// moves and abilities.
class TrainerPokemonDetails {
  /// Creates the details of [member] at the level cap [cap].
  TrainerPokemonDetails(
    this.data,
    this.member, {
    this.cap,
    required this.postGame,
    this.nickname,
    this.pp,
    this.fixedAbility,
    this.fixedHiddenAbility,
  });

  /// The nickname of a Pokémon of the imported save, shown instead of the
  /// species name.
  final String? nickname;

  /// The current PP of each move slot, for a Pokémon of the party.
  final List<int>? pp;

  /// The ability of a Pokémon of the imported save, shown instead of the
  /// abilities its selector allows.
  final AbilityEntry? fixedAbility;

  /// Whether the Pokémon of the imported save has its hidden ability.
  final bool? fixedHiddenAbility;

  /// The title of the card: the nickname, or the species name.
  String get title => nickname ?? name;

  /// The catalog.
  final DexData data;

  /// The trainer's Pokémon.
  final AreaTrainerPokemon member;

  /// Current level cap, used to resolve relative levels.
  final int? cap;

  /// Whether the Hall of Fame has been entered, which changes some relative
  /// levels.
  final bool postGame;

  /// The team configuration of the Pokémon: item, nature, IVs, EVs, moves
  /// and ability.
  JsonMap get configuration => member.configuration ?? const {};

  /// The displayed species, which may be a Mega Evolution of the team species.
  DexSpecies? get species => data.species[member.displaySpeciesId];

  /// The held item, if any.
  DexItems? get item => data.items[configuration['heldItemId']];

  /// The species name, or "Pokémon" when unknown.
  String get name => species?.name ?? 'Pokémon';

  /// Whether the level depends on the level cap or on the player's party.
  bool get relative =>
      member.level['kind'] == 'playerPartyMaximum' ||
      member.level['kind'] == 'levelCap';

  /// The resolved level, or `null` when it cannot be resolved.
  int? get level => DexPokemons.resolveTrainerLevel(
    member.level,
    levelCap: cap,
    partyMaximumLevel: cap,
    hallOfFame: postGame,
  );

  /// The level label, such as "Lv. 52", "Lv. +2" or "Lv. ?".
  String get levelLabel =>
      levelText('${level ?? (relative ? member.levelLabel : '?')}');

  /// The level label of the stats panel. Relative levels also show their offset
  /// to the cap, such as "Cap + 2 · Lv. 52".
  String get statsLevelLabel {
    final resolved = level;
    final levelText = resolved == 250 ? 'Lv. 1 stats' : levelLabel;
    if (!relative || resolved == null || cap == null) return levelText;
    final offset = resolved - cap!;
    final suffix = offset == 0
        ? ''
        : offset < 0
        ? ' − ${offset.abs()}'
        : ' + $offset';
    return 'Cap$suffix · $levelText';
  }

  Map<String, int> _values(String field) {
    final row = configuration[field];
    return row is Map
        ? {
            for (final stat in statNames)
              if (row[stat] is num) stat: (row[stat] as num).toInt(),
          }
        : const {};
  }

  /// IVs by catalog stat name. Unknown stats are left out.
  Map<String, int> get ivs => _values('ivs');

  /// EVs by catalog stat name. Unknown stats are left out.
  Map<String, int> get evs => _values('evs');

  int? get _natureId => configuration['natureId'] as int?;

  /// The nature name, or `null` when unknown.
  String? get natureName {
    final id = _natureId;
    return id != null && id >= 0 && id < data.natures.length
        ? data.natures[id]
        : null;
  }

  /// Returns the nature multiplier of [stat]: 1.1, 0.9 or 1.
  num natureModifier(String stat) {
    final id = _natureId;
    final raw = id == null
        ? null
        : data.source.natureRow(id)?['modifiers']?[stat];
    if (raw is num) return raw;
    final index = statNames.indexOf(stat) - 1;
    final modifiers = data.natureStats[_natureId];
    return modifiers != null && index >= 0 && index < modifiers.length
        ? 1 + modifiers[index] / 10
        : 1;
  }

  /// The computed stats at [level], by catalog stat name.
  ///
  /// Empty when the level, base stats or nature is unknown. Shedinja always has
  /// 1 HP, and level 250 uses level 1 stats.
  Map<String, int> get stats {
    final resolved = level;
    final base = species?.stats.toJson();
    final iv = ivs, ev = evs;
    if (resolved == null || base == null || natureName == null) return const {};
    final statLevel = resolved == 250 ? 1 : resolved;
    final result = <String, int>{};
    for (final (index, stat) in Stat.values.indexed) {
      if (stat == Stat.hp && species?.hasOneHp == true) {
        result[stat.key] = 1;
        continue;
      }
      final i = iv[stat.key], e = ev[stat.key];
      if (i == null || e == null) continue;
      result[stat.key] = stat.valueAt(
        base: base[index],
        level: statLevel,
        iv: i,
        ev: e,
        natureTenths: (natureModifier(stat.key) * 10).round(),
      );
    }
    return result;
  }

  /// The moves of the Pokémon.
  ///
  /// For a level-up learnset, these are the last four moves learned at or below
  /// the resolved level.
  List<DexMoves> get moves => [for (final (move, _) in movesWithPp) move];

  /// The moves with the current PP of their slot, when known.
  List<(DexMoves, int?)> get movesWithPp {
    final ids = jsonInts(configuration['moveIds']).toList();
    final slots = pp;
    if (slots != null) {
      return [
        for (final (index, id) in ids.indexed)
          if (data.moves[id] case final DexMoves move)
            (move, index < slots.length ? slots[index] : null),
      ];
    }
    final resolved = level;
    if (configuration['moveSelection'] == 'levelUpLearnset' &&
        (relative || ids.isEmpty) &&
        resolved != null) {
      ids.clear();
      for (final move
          in data.species[member.speciesId]?.levelupMoves ??
              const <DexSpeciesMoves>[]) {
        // Inferred: the default moveset uses the learnset randomizer, like
        // the level-up moves of the player's Pokémon.
        final id =
            member.randomizer?.moveId(move.moveId, member.speciesId) ??
            move.moveId;
        if (move.unlockLevel <= resolved && !ids.contains(id)) {
          ids.add(id);
          if (ids.length > 4) ids.removeAt(0);
        }
      }
    }
    return [
      for (final id in ids)
        if (data.moves[id] case final DexMoves move) (move, null),
    ];
  }

  bool get _mega => member.displaySpeciesId != member.speciesId;

  /// The ability selector, such as `hidden` or `randomAny`.
  String? get abilitySelection => configuration['abilitySelection'] as String?;

  /// Whether the Pokémon uses its hidden ability.
  bool get hiddenAbility =>
      fixedHiddenAbility ?? (!_mega && abilitySelection == 'hidden');

  /// Whether the ability is chosen at random by the game.
  bool get randomAbility =>
      fixedAbility == null &&
      !_mega &&
      (abilitySelection == 'randomNormal' || abilitySelection == 'randomAny');

  /// The possible abilities of the Pokémon.
  ///
  /// A Mega Evolution shows its only ability. Random selectors list every
  /// candidate.
  List<AbilityEntry> get abilities {
    if (fixedAbility case final AbilityEntry ability) return [ability];
    final references = species?.abilities ?? const <DexSpeciesAbilities>[];
    final slots = _mega
        ? List.generate(references.length, (i) => i)
        : switch (abilitySelection) {
            'normalFirst' => const [1],
            'normalSecond' => const [2],
            'hidden' => const [0],
            'randomNormal' => const [1, 2],
            'randomAny' => const [1, 2, 0],
            _ => const <int>[],
          };
    // The ability ID of the team belongs to the original species: a random
    // species uses the same slot of its own abilities.
    final explicitId = member.speciesId == member.originalSpeciesId
        ? configuration['abilityId'] as int?
        : null;
    final choices = <(int, int)>{};
    for (var slot in slots) {
      // A species without the chosen slot uses its first ability, as for
      // the player's Pokémon. It matters for random species.
      if (!_mega &&
          (slot >= references.length || references[slot].abilityId == 0)) {
        slot = 1;
      }
      if (slot >= references.length) continue;
      final ability = references[slot];
      if (ability.abilityId != 0 &&
          (_mega ||
              randomAbility ||
              explicitId == null ||
              explicitId == ability.abilityId)) {
        choices.add((ability.abilityId, ability.abilityNameIndex));
      }
    }
    if (!_mega &&
        !randomAbility &&
        choices.isEmpty &&
        explicitId != null &&
        explicitId > 0) {
      choices.add((explicitId, 0));
    }
    if (_mega && choices.length != 1) return const [];
    final random = member.randomizer;
    if (random != null && random.ability && !_mega) {
      final original = choices.toList();
      choices.clear();
      for (final (id, _) in original) {
        final randomId = random.abilityId(id, member.speciesId);
        choices.add((
          randomId,
          SaveRandomizer.nameIndex(data, member.speciesId, randomId),
        ));
      }
    }
    return [
      for (final (id, index) in choices)
        if (data.abilities[id] case final ability?)
          if (index >= 0 && index < ability.names.length)
            AbilityEntry(ability: ability, nameIndex: index),
    ];
  }
}
