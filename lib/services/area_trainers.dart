import 'dart:convert' show jsonEncode;
import 'dart:typed_data';

import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/models/stat.dart';

/// A trainer Pokémon as shown in the Area preview.
class AreaTrainerPokemon {
  /// Creates a trainer's Pokémon from its species and level definition.
  const AreaTrainerPokemon(
    this.speciesId,
    this.level, {
    this.shiny = false,
    this.initialStatus,
    this.configuration,
    int? displaySpeciesId,
    int? originalSpeciesId,
    this.randomizer,
  }) : displaySpeciesId = displaySpeciesId ?? speciesId,
       originalSpeciesId = originalSpeciesId ?? speciesId;

  /// The species of the team, after the species randomizer of the imported
  /// save.
  final int speciesId;

  /// The species written in the trainer's team, before any randomizer.
  final int originalSpeciesId;

  /// The randomizers of the imported save that change this Pokémon, or
  /// `null` when none applies: no randomizer, or a boss trainer.
  final SaveRandomizer? randomizer;

  /// Preview only; the stored team and base species ID remain unchanged.
  final int displaySpeciesId;

  /// The level definition: fixed, relative to the level cap, or relative to
  /// the player's party.
  final JsonMap level;

  /// Whether the Pokémon is shiny.
  final bool shiny;

  /// Status the Pokémon starts the battle with, such as `burn`, if any.
  final String? initialStatus;

  /// The team configuration: item, nature, IVs, EVs, moves and ability.
  final JsonMap? configuration;

  /// Short level label: the level, the offset such as `+2` for relative levels,
  /// or `?`.
  String get levelLabel {
    if (level['calculationIncomplete'] == true) return '?';
    if (level['kind'] == 'fixed') return '${level['value']}';
    if (level['kind'] == 'levelCap' || level['kind'] == 'playerPartyMaximum') {
      final adjustment = level['adjustment'] as int? ?? 0;
      return adjustment <= 0 ? '-${adjustment.abs()}' : '+$adjustment';
    }
    return '?';
  }

  /// Sentence that explains how the level is determined.
  String get levelDescription => level['calculationIncomplete'] == true
      ? 'Level calculation is not fully known.'
      : level['kind'] == 'playerPartyMaximum'
      ? 'Relative to the highest level in your party ($levelLabel).'
            '${level['beforeHallOfFameAdjustment'] == -2 ? ' Two levels lower before the Hall of Fame in Default mode.' : ''}'
      : level['kind'] == 'levelCap'
      ? 'Relative to the current level cap ($levelLabel).'
      : levelLabel == '?'
      ? 'Variable or unspecified level.'
      : 'Level $levelLabel';
}

/// A trainer of a battle, with its team.
class AreaTrainerPreview {
  /// Creates a trainer preview.
  const AreaTrainerPreview({
    required this.id,
    required this.name,
    required this.sprite,
    required this.pokemon,
    this.isPartner = false,
    this.teamSignature,
    this.battleFormat,
    this.equipmentIds = const [],
    this.className,
  });

  /// The trainer ID.
  final int id;

  /// The trainer name.
  final String name;

  /// The trainer class, such as "Leader", when the catalog has one.
  final String? className;

  /// The trainer sprite, as PNG bytes.
  final Uint8List sprite;

  /// The trainer's team.
  final List<AreaTrainerPokemon> pokemon;

  /// Whether the trainer fights alongside the player.
  final bool isPartner;

  /// Fingerprint of the team, used to tell teams apart.
  final String? teamSignature;

  /// Battle format set by the team, if any.
  final String? battleFormat;

  /// Items the trainer can use in battle.
  final List<int> equipmentIds;
}

/// A battle in an area: its opponents, format and rules, with the battles that
/// follow it.
class AreaTrainerBattle {
  /// Creates a battle.
  const AreaTrainerBattle({
    required this.id,
    required this.format,
    required this.trainers,
    this.rules = const [],
    this.following = const [],
    this.recordId,
    this.nextBattleId,
    this.activity,
    this.sourceTrainerId,
    this.rematchIndex,
    this.starterTypeIds = const [],
    this.randomTrainerIds = const [],
    this.encounterPhase,
  });

  /// Unique battle ID.
  final String id;

  /// Battle format, such as `single`, `double` or `backToBack`.
  final String format;

  /// Opponents and partners of the battle.
  final List<AreaTrainerPreview> trainers;

  /// Battle effects, such as weather or terrain.
  final List<JsonMap> rules;

  /// Battles fought right after this one.
  final List<AreaTrainerBattle> following;

  /// ID of the battle record.
  final String? recordId;

  /// ID of the next battle record, for battles fought in a row.
  final String? nextBattleId;

  /// Training or gambling activity of the battle, if any.
  final JsonMap? activity;

  /// ID of the trainer of the battle record.
  final int? sourceTrainerId;

  /// Rematch number, or 0 or `null` for the first battle.
  final int? rematchIndex;

  /// Starter types for which this team is used.
  final List<int> starterTypeIds;

  /// Trainers among which the opponent is picked at random.
  final List<int> randomTrainerIds;

  /// Story phase required by the battle, as `storyId:phase`.
  final String? encounterPhase;

  /// This battle followed by every battle fought after it.
  List<AreaTrainerBattle> get sequence => [this, ...following];

  /// Whether a single opponent fights a double battle alone.
  bool get isSingleTrainerDouble =>
      format == 'double' && trainers.length == 1 && !trainers.single.isPartner;

  /// Returns a copy of this battle with [battles] as its following battles.
  AreaTrainerBattle withFollowing(List<AreaTrainerBattle> battles) =>
      AreaTrainerBattle(
        id: id,
        format: format,
        trainers: trainers,
        rules: rules,
        recordId: recordId,
        nextBattleId: nextBattleId,
        following: battles,
        activity: activity,
        sourceTrainerId: sourceTrainerId,
        rematchIndex: rematchIndex,
        starterTypeIds: starterTypeIds,
        randomTrainerIds: randomTrainerIds,
        encounterPhase: encounterPhase,
      );

  /// Label of the battle format, or `null` for single battles.
  String? get formatLabel => switch (format) {
    'double' => 'Double Battle',
    'backToBack' => 'Back to Back',
    _ => null,
  };
}

/// Battles of an area that share the same level cap and conditions.
class AreaTrainerGroup {
  /// Creates a battle group.
  const AreaTrainerGroup({
    required this.cap,
    required this.conditions,
    required this.battles,
    this.conditionsIncomplete = false,
  });

  /// Level cap ID from which the battles are available.
  final int cap;

  /// Shared conditions, as short labels.
  final List<String> conditions;

  /// The battles of the group.
  final List<AreaTrainerBattle> battles;

  /// Whether the source marks the conditions as incomplete.
  final bool conditionsIncomplete;
}

class _TeamChoice {
  const _TeamChoice(this.preview, this.requirements);
  final AreaTrainerPreview preview;
  final List<Requirement> requirements;
}

class _BattleChoice {
  const _BattleChoice(this.trainers, this.requirements);
  final List<AreaTrainerPreview> trainers;
  final List<Requirement> requirements;
}

/// Battle records retain grouped opponents, partners and conditions.
class AreaTrainerCatalog {
  /// Creates the battle index of [data]. Results are cached per area and mode.
  AreaTrainerCatalog(this.data, {this.randomizer});

  /// The catalog.
  final DexData data;

  /// The randomizers of the imported save, applied to the teams of trainers
  /// who are not bosses, or `null`.
  final SaveRandomizer? randomizer;
  final _cache = <(DexAreas, GameMode), List<AreaTrainerGroup>>{};
  final _heldFormCache = <(int, int, GameMode), int>{};

  static dynamic _canonical(dynamic value) => value is Map
      ? {
          for (final key in value.keys.map((k) => k as String).toList()..sort())
            key: _canonical(value[key]),
        }
      : value is List
      ? value.map(_canonical).toList()
      : value;

  static String _signature(dynamic value) => jsonEncode(_canonical(value));

  /// Whether [requirements] never ask for the same setting both on and off.
  bool _consistent(List<Requirement> requirements) {
    final settings = requirements.whereType<SettingRequirement>();
    return settings.every(
      (left) => settings.every(
        (right) =>
            left.setting != right.setting || left.enabled == right.enabled,
      ),
    );
  }

  int _heldItemForm(JsonMap pokemon, GameMode mode) {
    final speciesId = pokemon['speciesId'] as int;
    final held = pokemon['heldItemId'];
    if (held is! int) return speciesId;
    return _heldFormCache.putIfAbsent((speciesId, held, mode), () {
      final candidates = <int>{};
      for (final rule in data.source.formChanges) {
        if (rule['heldItemForm'] != true ||
            rule['speciesId'] != speciesId ||
            rule['itemId'] != held) {
          continue;
        }
        final allowed = data.source
            .availability(rule)
            .orAlways
            .any(
              (a) =>
                  !a.requirementsIncomplete &&
                  _matches(a.requirements, mode) &&
                  a.requirements.every(
                    (r) =>
                        r is SettingRequirement &&
                        _setting(r.setting, mode) != null,
                  ),
            );
        if (!allowed) continue;
        candidates.addAll(
          jsonInts(rule['formSpeciesIds']).where((id) => id != speciesId),
        );
      }
      return candidates.length == 1 ? candidates.single : speciesId;
    });
  }

  /// Returns the battles of [area] in [mode], grouped by level cap and
  /// conditions.
  List<AreaTrainerGroup> groupsForArea(
    DexAreas area, {
    required GameMode mode,
  }) => _cache.putIfAbsent((area, mode), () => _groupsAt(area.id, mode));

  /// Returns every distinct team of [trainerId] available in [mode].
  List<AreaTrainerPreview> teamsForMode(
    int trainerId, {
    required GameMode mode,
  }) {
    return {
      for (final team in _teams(trainerId, false, mode))
        team.preview.teamSignature: team.preview,
    }.values.toList(growable: false);
  }

  /// Whether [trainerId] has at least one team available in [mode].
  bool hasTeamForMode(int trainerId, {required GameMode mode}) {
    final row = data.source.trainerRow(trainerId);
    return row != null && _availableTeams(row, mode).isNotEmpty;
  }

  bool? _setting(String name, GameMode mode) => switch (name) {
    'hardcore' || 'restrictedOrHardcore' => mode.isHardcore,
    'minimalGrinding' => mode.isMinimalGrinding,
    'easy' || 'restricted' => false,
    _ => null,
  };

  bool _matches(List<Requirement> requirements, GameMode mode) =>
      requirements.every((r) {
        if (r is! SettingRequirement) return true;
        final enabled = _setting(r.setting, mode);
        return enabled == null || enabled == r.enabled;
      });

  /// Whether [r] is a game mode setting, shown by the mode rather than as a
  /// condition.
  bool _isModeSetting(Requirement r, GameMode mode) =>
      r is SettingRequirement && _setting(r.setting, mode) != null;

  List<AreaTrainerGroup> _groupsAt(String areaId, GameMode mode) {
    final source = data.source;
    final groups = <String, List<AreaTrainerBattle>>{};
    final metadata = <String, (int, List<String>, bool, int, int)>{};
    final seen = <String>{};
    for (final battle in source.battlesAt(areaId)) {
      for (final variant in battle.availability.orAlways) {
        final requirements = variant.requirements;
        if (!_matches(requirements, mode)) continue;
        final ids = variant.opponentTrainerIds.isEmpty
            ? [battle.trainerId]
            : variant.opponentTrainerIds;
        final participants = <(int, bool)>[
          for (final id in ids) (id, false),
          if (variant.partnerTrainerId case final int partner) (partner, true),
        ];
        var choices = <_BattleChoice>[_BattleChoice([], requirements)];
        for (final participant in participants) {
          final teams = _teams(participant.$1, participant.$2, mode);
          choices = [
            for (final choice in choices)
              for (final team in teams)
                _BattleChoice(
                  [...choice.trainers, team.preview],
                  [...choice.requirements, ...team.requirements],
                ),
          ].where((choice) => _consistent(choice.requirements)).toList();
        }
        for (final choice in choices) {
          final randomTrainerIds = variant.selectionTrainerIds.isNotEmpty
              ? variant.selectionTrainerIds
              : battle.selectionTrainerIds;
          final activity = variant.activity ?? battle.activity;
          final conditions = <String>{
            for (final r in choice.requirements)
              if (!_isModeSetting(r, mode)) _condition(r),
            if (variant.stage == 'rematch')
              'Rematch${variant.rematchIndex == null ? '' : ' ${variant.rematchIndex}'}',
            if (_activityLabel(activity) case final String label) label,
            if (randomTrainerIds.isNotEmpty)
              'Random battle — one of ${randomTrainerIds.length} teams',
          }.toList()..sort();
          final cap = source.firstStage(
            Availability([Alternative(requirements: choice.requirements)]),
          );
          final incomplete = variant.requirementsIncomplete;
          final phase =
              choice.requirements.any(
                (r) =>
                    r is StoryPhaseRequirement && r.phase == 'secondEncounter',
              )
              ? 1
              : variant.rematchIndex ?? 0;
          final family =
              choice.requirements.any((r) => r is StarterTypeRequirement)
              ? 0
              : conditions.isNotEmpty
              ? 1
              : 2;
          final key = jsonEncode([cap, phase, conditions, incomplete]);
          final format =
              choice.trainers.length == 1 &&
                  choice.trainers.single.battleFormat == 'double'
              ? 'double'
              : variant.format ?? 'single';
          final rules = variant.rules;
          // Compare complete teams, not only the six sprites and levels:
          // moves, items, abilities, IVs/EVs and initial states can differ.
          final identity = _signature([
            key,
            format,
            rules,
            activity,
            battle.nextBattleId,
            [for (final r in choice.requirements) '$r'],
            for (final t in choice.trainers)
              [
                t.id,
                t.isPartner,
                t.teamSignature,
                for (final p in t.pokemon)
                  [p.speciesId, p.shiny, p.level, p.initialStatus],
              ],
          ]);
          if (!seen.add(identity)) continue;
          metadata[key] = (cap, conditions, incomplete, phase, family);
          (groups[key] ??= []).add(
            AreaTrainerBattle(
              id: '${battle.id}:${groups[key]?.length ?? 0}',
              recordId: battle.id,
              nextBattleId: battle.nextBattleId,
              activity: activity,
              sourceTrainerId: battle.trainerId,
              rematchIndex: variant.rematchIndex,
              starterTypeIds: [
                for (final r in choice.requirements)
                  if (r case StarterTypeRequirement(:final typeIds)) ...typeIds,
              ],
              randomTrainerIds: randomTrainerIds,
              encounterPhase: choice.requirements
                  .whereType<StoryPhaseRequirement>()
                  .map((r) => '${r.storyId}:${r.phase}')
                  .firstOrNull,
              rules: rules,
              format: format,
              trainers: List.unmodifiable(choice.trainers),
            ),
          );
        }
      }
    }
    // Progression and encounter phase take precedence; keep all starter
    // alternatives together before unrelated fights such as Oak's challenge.
    final keys = groups.keys.toList();
    final order = {for (var i = 0; i < keys.length; i++) keys[i]: i};
    keys.sort((a, b) {
      final comparison = metadata[a]!.$1.compareTo(metadata[b]!.$1);
      if (comparison != 0) return comparison;
      final directA = metadata[a]!.$2.isEmpty && !metadata[a]!.$3;
      final directB = metadata[b]!.$2.isEmpty && !metadata[b]!.$3;
      if (directA != directB) return directA ? -1 : 1;
      final phase = metadata[a]!.$4.compareTo(metadata[b]!.$4);
      if (phase != 0) return phase;
      final family = metadata[a]!.$5.compareTo(metadata[b]!.$5);
      return family != 0 ? family : order[a]!.compareTo(order[b]!);
    });
    return List.unmodifiable([
      for (final key in keys)
        AreaTrainerGroup(
          cap: metadata[key]!.$1,
          conditions: List.unmodifiable(metadata[key]!.$2),
          conditionsIncomplete: metadata[key]!.$3,
          battles: List.unmodifiable(_sequences(groups[key]!)),
        ),
    ]);
  }

  List<AreaTrainerBattle> _sequences(List<AreaTrainerBattle> battles) {
    final byId = <String, List<AreaTrainerBattle>>{};
    for (final battle in battles) {
      if (battle.recordId != null) (byId[battle.recordId!] ??= []).add(battle);
    }
    final next = <AreaTrainerBattle, AreaTrainerBattle>{};
    final parents = <AreaTrainerBattle, List<AreaTrainerBattle>>{};
    for (final battle in battles) {
      final targets = byId[battle.nextBattleId] ?? [];
      if (targets.length != 1 || targets.single == battle) continue;
      next[battle] = targets.single;
      (parents[targets.single] ??= []).add(battle);
    }
    // Ambiguous/shared continuations stay independent. Only a unique chain
    // with the same effective condition group is represented as one card.
    next.removeWhere((_, target) => parents[target]!.length != 1);
    final children = next.values.toSet();
    final consumed = <AreaTrainerBattle>{};
    final result = <AreaTrainerBattle>[];
    for (final root in battles.where((b) => !children.contains(b))) {
      final chain = <AreaTrainerBattle>[];
      final seen = <AreaTrainerBattle>{root};
      var current = root;
      while (next[current] != null && seen.add(next[current]!)) {
        current = next[current]!;
        chain.add(current);
      }
      consumed.add(root);
      consumed.addAll(chain);
      result.add(root.withFollowing(chain));
    }
    // Defensive fallback for malformed external files containing a cycle.
    result.addAll(battles.where((b) => !consumed.contains(b)));
    return result;
  }

  Iterable<({JsonMap team, List<Requirement> requirements})> _availableTeams(
    JsonMap row,
    GameMode mode,
  ) sync* {
    for (final team in jsonObjects(row['teams'])) {
      for (final alternative in data.source.availability(team).orAlways) {
        if (_matches(alternative.requirements, mode)) {
          yield (team: team, requirements: alternative.requirements);
        }
      }
    }
  }

  List<_TeamChoice> _teams(int id, bool partner, GameMode mode) {
    final row = data.source.trainerRow(id);
    if (row == null) return [];
    final random =
        randomizer?.isBossTrainer(id, row['classId'] as int?) == false
        ? randomizer
        : null;
    return [
      for (final (:team, :requirements) in _availableTeams(row, mode))
        _TeamChoice(
          AreaTrainerPreview(
            id: id,
            name: areaTrainerName(
              (row['displayName'] ?? row['name']) as String,
            ),
            sprite: data.source.image('trainers', '${row['spriteId']}'),
            isPartner: partner,
            equipmentIds: jsonInts(row['itemIds']),
            className: row['className'] as String?,
            battleFormat: team['format'] as String?,
            teamSignature: _signature({
              'trainerItems': row['itemIds'],
              for (final entry in team.entries)
                if (entry.key != 'availability') entry.key: entry.value,
            }),
            pokemon: [
              for (final p in jsonObjects(team['pokemon']))
                _member(p, mode, random),
            ],
          ),
          requirements,
        ),
    ];
  }

  /// A team member, with the species chosen by [random] when the
  /// randomizers of the save apply to its trainer. The game creates the
  /// Pokémon with the random species, then gives it the team's moves, item
  /// and ability slot.
  AreaTrainerPokemon _member(JsonMap p, GameMode mode, SaveRandomizer? random) {
    final original = p['speciesId'] as int;
    final species = random?.speciesId(original) ?? original;
    final member = species == original ? p : {...p, 'speciesId': species};
    return AreaTrainerPokemon(
      species,
      jsonObject(p['level']),
      shiny: p['shiny'] == true,
      initialStatus: p['initialStatus'] as String?,
      configuration: p,
      displaySpeciesId: _heldItemForm(member, mode),
      originalSpeciesId: original,
      randomizer: random,
    );
  }

  String _condition(Requirement r) => switch (r) {
    StoryPhaseRequirement(storyId: 'route22Rival', :final phase) =>
      phase == 'secondEncounter' ? 'Second encounter' : 'First encounter',
    StarterTypeRequirement(typeIds: []) => 'Starter condition not specified',
    StarterTypeRequirement(:final typeIds) =>
      'If you chose a ${typeIds.map((id) => data.types[id]?.name ?? 'Unknown').join(' or ')}-type starter',
    MilestoneRequirement(:final milestoneId, :final completed) =>
      '${completed ? 'After' : 'Before'} '
          '${data.source.milestones.where((m) => m['id'] == milestoneId).firstOrNull?['label'] ?? 'the required milestone'}',
    ItemQuantityRequirement(
      :final itemId,
      :final comparison,
      :final quantity,
    ) =>
      _itemCondition(
        data.items[itemId]?.name ?? 'the required item',
        comparison,
        quantity,
      ),
    SettingRequirement(:final setting, :final enabled, :final challenge) => () {
      final name = setting == 'trainingTeam'
          ? challenge == 'puzzle'
                ? 'Puzzle challenge'
                : 'Training team'
          : 'Special mode';
      return enabled ? name : 'Without ${name.toLowerCase()}';
    }(),
    TrainerDefeatedRequirement(:final trainerId) => () {
      final row = data.source.trainerRow(trainerId);
      return 'After defeating ${row?['displayName'] ?? row?['name'] ?? 'the required trainer'}';
    }(),
    _ => 'Other conditions apply',
  };

  static String _itemCondition(String name, Comparison comparison, int count) =>
      switch (comparison) {
        Comparison.lt => 'If you have fewer than $count × $name',
        Comparison.eq => 'If you have exactly $count × $name',
        Comparison.le => 'If you have at most $count × $name',
        Comparison.gt => 'If you have more than $count × $name',
        _ => 'If you have ${count == 1 ? name : '$count × $name'}',
      };
}

/// Force text presentation of the gender characters on emoji-capable devices.
String areaTrainerName(String name) => name.replaceAllMapped(
  RegExp(r'([♀♂])[\uFE0E\uFE0F]?'),
  (match) => '${match[1]}\uFE0E',
);

/// Returns the displayed level text for the short [label]: `Lv. 52`,
/// `Lv. +2`, or just `Lv.` when the level equals the cap (`-0`).
String levelText(String label) => label == '-0' ? 'Lv.' : 'Lv. $label';

/// Formats [amount] as Poké Dollars, such as `$12,500`.
String areaTrainerMoney(int amount) => '\$${formatAmount(amount)}';

String? _activityLabel(dynamic value) {
  if (value is! Map) return null;
  final price = value['price'] is int
      ? ' · ${areaTrainerMoney(value['price'] as int)}'
      : '';
  return switch (value['kind']) {
    'puzzle' => 'Puzzle challenge',
    'metronomeGambling' => 'Metronome gambling',
    'evTraining' =>
      '${Stat.byKey(value['stat'])?.longLabel ?? 'Stat'} EV Training$price',
    'experienceTraining' => 'EXP Training$price',
    _ => null,
  };
}

/// Returns the labels of the battle effects in [rules]. Preset labels come
/// from data.json.
List<String> areaBattleEffectLabels(
  DexData data,
  List<JsonMap> rules, {
  Iterable<AreaTrainerPreview>? trainers,
}) {
  String species(dynamic id) => data.species[id]?.name ?? 'Pokémon';
  const statuses = {
    'poison': 'poisoned',
    'burn': 'burned',
    'frostbite': 'frostbitten',
    'paralysis': 'paralyzed',
    'toxicPoison': 'badly poisoned',
  };
  final labels = <String>[];
  final opponents = trainers
      ?.where((t) => !t.isPartner)
      .expand((t) => t.pokemon)
      .map((p) => p.speciesId)
      .toSet();
  final targets = {
    for (final rule in rules)
      if (rule['kind'] == 'transformOnFaint' &&
          (opponents == null || opponents.contains(rule['sourceSpeciesId'])))
        rule['targetSpeciesId'],
  };
  final statusesBySlots = <(String, bool), Set<int>>{};
  for (final rule in rules) {
    switch (rule['kind']) {
      case 'weather':
      case 'terrain':
      case 'battleEffect':
        if (rule['label'] is String) labels.add(rule['label'] as String);
      case 'transformOnFaint':
        if (opponents != null && !opponents.contains(rule['sourceSpeciesId'])) {
          continue;
        }
        final recovery = [
          if (rule['restoreHp'] == 'maximum') 'full HP',
          if (rule['resetStatStages'] == true) 'stat changes reset',
        ];
        labels.add(
          '${species(rule['sourceSpeciesId'])} → ${species(rule['targetSpeciesId'])} on fainting'
          '${recovery.isEmpty ? '' : ' (${recovery.join(', ')})'}',
        );
      case 'transformationMoveChange':
        if (!targets.contains(rule['targetSpeciesId'])) continue;
        final move =
            data.moves[rule['replacementMoveId']]?.name ?? 'a different move';
        labels.add(
          '${species(rule['targetSpeciesId'])}: move ${(rule['moveIndex'] as int? ?? 0) + 1} becomes $move',
        );
      case 'playerPartyStatus':
        final key = (rule['status'] as String, rule['checkImmunities'] == true);
        (statusesBySlots[key] ??= {}).add((rule['partySlot'] as int? ?? 0) + 1);
      case 'opponentPartyStatus':
        labels.add(
          'Opponent’s team starts ${statuses[rule['status']] ?? rule['status']}',
        );
      default:
        labels.add('Additional battle effect');
    }
  }
  for (final entry in statusesBySlots.entries) {
    final slots = entry.value.toList()..sort();
    labels.add(
      'Your Pokémon ${slots.join(', ')} ${slots.length == 1 ? 'starts' : 'start'} '
      '${statuses[entry.key.$1] ?? entry.key.$1}${entry.key.$2 ? ' (unless immune)' : ''}',
    );
  }
  return labels.toSet().toList();
}

/// Returns a label for each Pokémon of [trainer] that starts the battle with a
/// status, such as "Brock: Onix starts burned".
List<String> areaTrainerStatusLabels(DexData data, AreaTrainerPreview trainer) {
  const names = {
    'poison': 'poisoned',
    'burn': 'burned',
    'frostbite': 'frostbitten',
    'paralysis': 'paralyzed',
    'toxicPoison': 'badly poisoned',
  };
  return [
    for (final member in trainer.pokemon)
      if (member.initialStatus != null)
        '${trainer.name}: ${data.species[member.displaySpeciesId]?.name ?? 'Pokémon'} starts '
            '${names[member.initialStatus] ?? member.initialStatus}',
  ];
}
