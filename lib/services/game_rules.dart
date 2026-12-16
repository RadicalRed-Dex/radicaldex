import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/game_mode.dart';

import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/catalog_source.dart';

/// Read-only mode rules shared by the acquisition and ability views.
class GameRules {
  /// Creates the rules of [data] for [mode].
  const GameRules(this.data, {this.mode = GameMode.normal});

  /// The catalog the rules come from.
  final DexData data;

  /// The game mode whose rules apply.
  final GameMode mode;

  bool get _hardcore => mode.isHardcore;

  /// Whether the setting requirements in [requirements] match the current
  /// modes.
  ///
  /// Requirements of other kinds are ignored.
  bool matches(Iterable<Requirement> requirements) {
    final settings = {
      'hardcore': mode.isHardcore,
      'restrictedOrHardcore': mode.isHardcore,
      'minimalGrinding': mode.isMinimalGrinding,
      'easy': false,
      'restricted': false,
    };
    return requirements.every(
      (r) => switch (r) {
        SettingRequirement(:final setting, :final enabled) =>
          settings[setting] == null || settings[setting] == enabled,
        _ => true,
      },
    );
  }

  /// Returns the alternatives of the `availability` of [row] that are
  /// possible in the current modes. See [alternatives].
  List<Alternative> alternativesOf(Map<Object?, Object?> row) =>
      alternatives(data.source.availability(row));

  /// Returns the alternatives of [availability] that are possible in the
  /// current modes.
  ///
  /// An empty availability means "always available". Two alternatives that only
  /// differ by opposite quantity conditions (for example "has the item" and
  /// "does not have it") are merged into one.
  List<Alternative> alternatives(Availability availability) {
    final allowed = availability.orAlways
        .where((alternative) => matches(alternative.requirements))
        .toList();
    // A / not-A branches with identical rewards do not restrict acquisition.
    // Keep other alternatives, including partially described branches.
    var merged = true;
    while (merged) {
      merged = false;
      for (var i = 0; i < allowed.length && !merged; i++) {
        for (var j = i + 1; j < allowed.length; j++) {
          final a = allowed[i], b = allowed[j];
          if (!a.sameOutcome(b)) continue;
          final onlyA = a.requirements
              .where((r) => !b.requirements.contains(r))
              .toList();
          final onlyB = b.requirements
              .where((r) => !a.requirements.contains(r))
              .toList();
          if (onlyA.length != 1 ||
              onlyB.length != 1 ||
              !_opposites(onlyA.single, onlyB.single)) {
            continue;
          }
          allowed[i] = a.withRequirements([
            for (final r in a.requirements)
              if (r != onlyA.single) r,
          ]);
          allowed.removeAt(j);
          merged = true;
          break;
        }
      }
    }
    return allowed;
  }

  /// Whether [a] and [b] are the same quantity condition with opposite
  /// comparisons, such as "has the item" and "does not have it".
  static bool _opposites(Requirement a, Requirement b) {
    bool opposite(Comparison x, Comparison y) =>
        x != Comparison.eq && x != Comparison.ne && y == x.opposite;
    return switch ((a, b)) {
      (final ItemQuantityRequirement a, final ItemQuantityRequirement b) =>
        a.itemId == b.itemId &&
            a.quantity == b.quantity &&
            opposite(a.comparison, b.comparison),
      (
        final CurrencyBalanceRequirement a,
        final CurrencyBalanceRequirement b,
      ) =>
        a.currency == b.currency &&
            a.value == b.value &&
            opposite(a.comparison, b.comparison),
      _ => false,
    };
  }

  /// Returns the ability ID that replaces [original] for [speciesId] in the
  /// current mode.
  ///
  /// Only Hardcore mode changes abilities.
  int abilityId(int speciesId, int original) {
    if (!_hardcore) return original;
    final rules = data.source.abilityRules;
    // Explicit unchanged species exceptions also take priority.
    return (rules['speciesOverrides']['$speciesId']?['$original'] ??
            rules['replacements']['$original'] ??
            original)
        as int;
  }

  /// Compatibility is checked by the caller. Gift moves are received already
  /// known, so a learning ban must not remove an otherwise available gift.
  bool moveLearningAvailable(
    int speciesId,
    int moveId, {
    String method = 'level',
  }) {
    if (!_hardcore || method == 'gift') return true;
    final rules = data.source.moveLearningRules;
    if (jsonInts(rules['bannedMoveIds']).contains(moveId)) return false;
    return jsonObjects(rules['restrictedMoveRules'])
        .where((r) => jsonInts(r['moveIds']).contains(moveId))
        .every((r) => jsonInts(r['allowedSpeciesIds']).contains(speciesId));
  }

  /// Whether the tutor move [moveId] can be learned by at least one species in
  /// the current mode.
  bool tutorAvailable(int moveId) {
    if (!_hardcore) return true;
    final learners = data.views
        .of(_TutorLearners.view, () => _TutorLearners(data))
        .bySpecies;
    return (learners[moveId] ?? const <int>[]).any(
      (id) => moveLearningAvailable(id, moveId, method: 'tutor'),
    );
  }

  /// Returns the wild held items of [species] with their rate in percent: 50
  /// for the common slot, 5 for the rare one, 100 when both slots hold the same
  /// item.
  List<({int itemId, int rate})> heldItems(DexSpecies species) {
    final row = data.source.speciesRow(species.id)!;
    final slots = <int, int>{
      for (final slot in jsonObjects(row['wildHeldItems']))
        if (alternativesOf(slot).isNotEmpty)
          slot['slot'] as int: slot['itemId'] as int,
    };
    final common = slots[0] ?? 0, rare = slots[1] ?? 0;
    if (common != 0 && common == rare && data.items.containsKey(common)) {
      return [(itemId: common, rate: 100)];
    }
    return [
      if (common != 0 && data.items.containsKey(common))
        (itemId: common, rate: 50),
      if (rare != 0 && data.items.containsKey(rare)) (itemId: rare, rate: 5),
    ];
  }
}

/// The species able to learn each tutor move, built once per catalog:
/// scanning every species on each call stutters long lists.
class _TutorLearners {
  static const view = ViewKey<_TutorLearners>('tutor learners');

  _TutorLearners(DexData data) {
    for (final species in data.species.values) {
      for (final moveId in species.tutorMoves.toSet()) {
        (bySpecies[moveId] ??= []).add(species.id);
      }
    }
  }

  /// Species IDs by tutor move ID.
  final bySpecies = <int, List<int>>{};
}
