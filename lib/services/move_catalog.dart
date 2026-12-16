import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_moves.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/game_rules.dart';

/// How a species learns a move. [label] is shown on the method buttons.
enum MoveLearnMethod {
  /// Learned by leveling up.
  level('Level'),

  /// Taught by a TM.
  tm('TM'),

  /// Inherited as an egg move.
  egg('Egg'),

  /// Taught by a move tutor.
  tutor('Tutor'),

  /// Known by a gift Pokémon only.
  gift('Gift');

  /// Creates a learn method with its button label.
  const MoveLearnMethod(this.label);

  /// Label shown for this method.
  final String label;
}

/// A move learned by a species, with the label shown before it (level, TM name,
/// or nothing).
class PokemonMoveEntry {
  /// Creates a learned move entry.
  const PokemonMoveEntry(this.move, {this.prefix});

  /// The move.
  final DexMoves move;

  /// Text shown before the move, such as the level or the TM name.
  final String? prefix;
}

/// Species that learn a move at the same level.
class MoveLevelGroup {
  /// Creates a level group.
  const MoveLevelGroup(this.level, this.pokemon);

  /// The level at which the move is learned.
  final int level;

  /// Species of the group, sorted by Pokédex number.
  final List<DexSpecies> pokemon;
}

/// Species that learn a move from the same tutor.
class MoveTutorGroup {
  /// Creates a tutor group.
  const MoveTutorGroup({
    required this.areaName,
    required this.capId,
    required this.pokemon,
    this.sprites = const [],
    this.areaIndex,
  });

  /// Name of the tutor's area, if known.
  final String? areaName;

  /// Index of the tutor's area in the area list, used to open it.
  final int? areaIndex;

  /// Level cap ID from which the tutor is available.
  final int? capId;

  /// Species that can learn the move from this tutor.
  final List<DexSpecies> pokemon;

  /// Sprites of the tutor NPCs.
  final List<Uint8List> sprites;
}

/// Every species that can learn one move, grouped by learn method.
class MoveLearners {
  /// Creates the learners of a move.
  const MoveLearners({
    required this.level,
    required this.tm,
    required this.egg,
    required this.tutor,
    this.gift = const [],
  });

  /// Level-up learners, grouped by level.
  final List<MoveLevelGroup> level;

  /// TM learners.
  final List<DexSpecies> tm;

  /// Egg move learners.
  final List<DexSpecies> egg;

  /// Tutor learners, grouped by tutor.
  final List<MoveTutorGroup> tutor;

  /// Species that receive the move as an exclusive gift.
  final List<DexSpecies> gift;

  /// Whether at least one species learns the move with [method].
  bool hasResults(MoveLearnMethod method) => switch (method) {
    MoveLearnMethod.level => level.isNotEmpty,
    MoveLearnMethod.tm => tm.isNotEmpty,
    MoveLearnMethod.egg => egg.isNotEmpty,
    MoveLearnMethod.tutor => tutor.isNotEmpty,
    MoveLearnMethod.gift => gift.isNotEmpty,
  };

  /// The learn methods that have at least one learner.
  List<MoveLearnMethod> get availableMethods =>
      MoveLearnMethod.values.where(hasResults).toList(growable: false);
}

/// Derived from ROM data; empty/missing TM and tutor slots are never moves.
class MoveCatalog {
  static const _view = ViewKey<MoveCatalog>('moves');

  MoveCatalog._(this.data, GameMode mode, this.randomizer)
    : rules = GameRules(data, mode: mode) {
    moves = List.unmodifiable(
      data.moves.values.toList()..sort((a, b) => a.name.compareTo(b.name)),
    );
    for (final row in data.source.acquisitions) {
      if (row.kind != AcquisitionKind.pokemon ||
          rules.alternatives(row.availability).isEmpty) {
        continue;
      }
      if (row.speciesId case final speciesId?) {
        (_giftMoves[speciesId] ??= <int>{}).addAll(row.exclusiveMoveIds);
      }
    }
  }

  /// The catalog.
  final DexData data;

  /// Game rules of the current modes.
  final GameRules rules;

  /// Learn methods other than gifts.
  static const ordinaryMethods = [
    MoveLearnMethod.level,
    MoveLearnMethod.tm,
    MoveLearnMethod.egg,
    MoveLearnMethod.tutor,
  ];

  /// Every move, sorted by name.
  late final List<DexMoves> moves;
  final _learners = <int, MoveLearners>{};
  final _giftMoves = <int, Set<int>>{};

  /// Returns the cached move catalog of [data] for the given modes, building it
  /// on first use.
  factory MoveCatalog.fromData(
    DexData data, {
    GameMode mode = GameMode.normal,
  }) {
    final randomizer = SaveRandomizer.current(data);
    return data.views.of(_view, () => MoveCatalog._(data, mode, randomizer), (
      mode,
      randomizer?.signature,
    ));
  }

  /// The randomizers of the imported save, or `null`. Only level-up moves
  /// are randomized.
  final SaveRandomizer? randomizer;

  /// The move [species] learns at a level-up instead of [moveId].
  int _levelMove(DexSpecies species, int moveId) =>
      randomizer?.moveId(moveId, species.id) ?? moveId;

  // Exclusivity refers to the species' base learnset, independently of HC bans.
  // A gift is not made exclusive merely because a normal learning method is banned.
  bool _ordinaryLearnable(DexSpecies species, int moveId) =>
      species.levelupMoves.any((entry) => entry.moveId == moveId) ||
      species.tmMoves.any((slot) => data.tmMoves[slot] == moveId) ||
      species.eggMoves.contains(moveId) ||
      species.tutorMoves.contains(moveId);

  Iterable<int> _exclusiveGifts(DexSpecies species) =>
      (_giftMoves[species.id] ?? const <int>{}).where(
        (id) => data.moves.containsKey(id) && !_ordinaryLearnable(species, id),
      );

  /// Returns the damage category ID of [move] (0, 1 or 2). Unknown values fall
  /// back to 0.
  static int category(DexMoves move) =>
      move.split >= 0 && move.split <= 2 ? move.split : 0;

  /// Returns the moves whose name contains [name], filtered by [type] and
  /// [categoryId] when they are not -1.
  List<DexMoves> search({String? name, int type = -1, int categoryId = -1}) {
    final query = (name ?? '').trim().toLowerCase();
    return moves
        .where(
          (move) =>
              move.name.toLowerCase().contains(query) &&
              (type == -1 || move.type == type) &&
              (categoryId == -1 || category(move) == categoryId),
        )
        .toList();
  }

  /// Returns the moves [species] learns with [method] in the current modes,
  /// with their display prefix.
  ///
  /// Moves banned in Hardcore mode are left out. Exclusive gift moves are
  /// listed with level-up moves.
  List<PokemonMoveEntry> movesFor(DexSpecies species, MoveLearnMethod method) {
    final result = <PokemonMoveEntry>[];
    void add(int? id, {String? prefix, bool gift = false}) {
      if (id == null || id == 0) return;
      if (!rules.moveLearningAvailable(
        species.id,
        id,
        method: gift ? 'gift' : method.name,
      )) {
        return;
      }
      final move = data.moves[id];
      if (move != null) result.add(PokemonMoveEntry(move, prefix: prefix));
    }

    switch (method) {
      case MoveLearnMethod.level:
        for (final move in _exclusiveGifts(species)) {
          add(move, prefix: 'Gift', gift: true);
        }
        for (final entry in species.levelupMoves) {
          // The game checks the Hardcore bans on the original move, then
          // randomizes it.
          if (randomizer == null) {
            add(entry.moveId, prefix: '${entry.unlockLevel}');
          } else if (rules.moveLearningAvailable(species.id, entry.moveId)) {
            final move = data.moves[_levelMove(species, entry.moveId)];
            if (move != null) {
              result.add(
                PokemonMoveEntry(move, prefix: '${entry.unlockLevel}'),
              );
            }
          }
        }
        break;
      case MoveLearnMethod.tm:
        for (final slot in species.tmMoves) {
          final machine = data.source.machineRow(slot);
          final label = machine == null
              ? null
              : data.items[machine['itemId']]?.name;
          add(data.tmMoves[slot], prefix: label ?? '$slot');
        }
        break;
      case MoveLearnMethod.egg:
        for (final id in species.eggMoves) {
          add(id);
        }
        break;
      case MoveLearnMethod.tutor:
        for (final id in species.tutorMoves) {
          add(id);
        }
        break;
      case MoveLearnMethod.gift:
        for (final move in _exclusiveGifts(species)) {
          add(move, prefix: 'Gift', gift: true);
        }
        break;
    }
    return result;
  }

  List<DexSpecies> _sorted(Iterable<DexSpecies> species) {
    final result = {for (final s in species) s.id: s}.values.toList();
    result.sort((a, b) {
      final number = a.dexID.compareTo(b.dexID);
      return number != 0 ? number : a.id.compareTo(b.id);
    });
    return List.unmodifiable(result);
  }

  /// Returns the species that can learn [moveId], cached per move.
  MoveLearners learnersFor(int moveId) =>
      _learners.putIfAbsent(moveId, () => _buildLearners(moveId));

  MoveLearners _buildLearners(int moveId) {
    final level = <int, List<DexSpecies>>{};
    final tm = <DexSpecies>[];
    final egg = <DexSpecies>[];
    final gift = <DexSpecies>[];
    final tutorSlots = <int, List<DexSpecies>>{};
    for (final species in data.species.values) {
      for (final entry in species.levelupMoves) {
        if (_levelMove(species, entry.moveId) == moveId &&
            rules.moveLearningAvailable(species.id, entry.moveId)) {
          (level[entry.unlockLevel] ??= []).add(species);
        }
      }
      if (species.tmMoves.any((slot) => data.tmMoves[slot] == moveId) &&
          rules.moveLearningAvailable(species.id, moveId, method: 'tm')) {
        tm.add(species);
      }
      if (species.eggMoves.contains(moveId) &&
          rules.moveLearningAvailable(species.id, moveId, method: 'egg')) {
        egg.add(species);
      }
      if (_exclusiveGifts(species).contains(moveId)) gift.add(species);
      for (final slot in species.tutorMoves) {
        if (slot == moveId &&
            rules.moveLearningAvailable(species.id, moveId, method: 'tutor')) {
          (tutorSlots[slot] ??= []).add(species);
        }
      }
    }

    final tutor = <MoveTutorGroup>[];
    final placedSlots = <int>{};
    for (final (areaIndex, area) in data.areas.indexed) {
      for (final availability in area.tutors) {
        final pokemon = <DexSpecies>[];
        final sprites = <Uint8List>[];
        for (final slot in availability.tutorMoveIds.toSet()) {
          if (slot != moveId) continue;
          placedSlots.add(slot);
          pokemon.addAll(tutorSlots[slot] ?? const <DexSpecies>[]);
          for (final image in area.tutorSprites[slot] ?? const <Uint8List>[]) {
            if (!sprites.any((existing) => listEquals(existing, image))) {
              sprites.add(image);
            }
          }
        }
        if (pokemon.isNotEmpty) {
          tutor.add(
            MoveTutorGroup(
              areaName: area.name,
              areaIndex: areaIndex,
              capId: availability.cap,
              pokemon: _sorted(pokemon),
              sprites: List.unmodifiable(sprites),
            ),
          );
        }
      }
    }
    // Preserve compatible Pokemon even if an updated export lacks a location.
    final unplaced = tutorSlots.entries
        .where((e) => !placedSlots.contains(e.key))
        .expand((e) => e.value);
    if (unplaced.isNotEmpty) {
      tutor.add(
        MoveTutorGroup(areaName: null, capId: null, pokemon: _sorted(unplaced)),
      );
    }
    final levels = level.keys.toList()..sort();
    return MoveLearners(
      level: List.unmodifiable([
        for (final value in levels)
          MoveLevelGroup(value, _sorted(level[value]!)),
      ]),
      tm: _sorted(tm),
      egg: _sorted(egg),
      tutor: List.unmodifiable(tutor),
      gift: _sorted(gift),
    );
  }
}
