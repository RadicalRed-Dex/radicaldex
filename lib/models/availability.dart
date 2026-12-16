import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/stat.dart';

/// When something of the catalog is available: alternatives joined by OR,
/// each with requirements joined by AND.
///
/// Read once from an `availability` list of data.json, which every
/// acquisition, battle, form change, evolution, held item and trainer team
/// has. An empty list means one alternative without requirements.
class Availability {
  /// Wraps [alternatives].
  const Availability(this.alternatives);

  /// Reads an `availability` list. `null` gives an empty availability.
  ///
  /// Throws a [FormatException] for an unknown requirement or cost.
  factory Availability.fromJson(Object? json) => Availability(
    List.unmodifiable(jsonObjects(json).map(Alternative.fromJson)),
  );

  /// The alternatives as written in the catalog, possibly none.
  final List<Alternative> alternatives;

  /// The alternatives, with one alternative without requirements when the
  /// catalog lists none.
  List<Alternative> get orAlways =>
      alternatives.isEmpty ? const [Alternative.always] : alternatives;
}

/// Reads a battle `selection`: the trainers the opponent is picked from at
/// random. `null` gives an empty list.
List<int> randomSelection(Object? json) {
  if (json == null) return const [];
  if ((json as Map)['kind'] != 'random') {
    throw FormatException('Unknown battle selection: ${json['kind']}');
  }
  return List.unmodifiable(jsonInts(json['trainerIds']));
}

/// One way to meet an [Availability]: requirements that must all hold, and
/// what the player gets or fights in that case.
///
/// The fields after [costs] only appear in some collections: [quantity],
/// [shiny] and [pokemon] in acquisitions, the battle fields in battles.
class Alternative {
  /// Creates an alternative.
  const Alternative({
    this.requirements = const [],
    this.requirementsIncomplete = false,
    this.costs = const [],
    this.quantity,
    this.shiny,
    this.pokemon,
    this.opponentTrainerIds = const [],
    this.partnerTrainerId,
    this.format,
    this.stage,
    this.rematchIndex,
    this.rules = const [],
    this.activity,
    this.selectionTrainerIds = const [],
  });

  /// An alternative without requirements.
  static const always = Alternative();

  /// Reads an alternative of an `availability` list.
  factory Alternative.fromJson(JsonMap json) => Alternative(
    requirements: List.unmodifiable(
      jsonObjects(json['requirements']).map(Requirement.fromJson),
    ),
    requirementsIncomplete: json['requirementsIncomplete'] == true,
    costs: List.unmodifiable(jsonObjects(json['costs']).map(Cost.fromJson)),
    quantity: json['quantity'] as int?,
    shiny: json['shiny'] as bool?,
    pokemon: json['pokemon'] == null ? null : jsonObject(json['pokemon']),
    opponentTrainerIds: List.unmodifiable(jsonInts(json['opponentTrainerIds'])),
    partnerTrainerId: json['partnerTrainerId'] as int?,
    format: json['format'] as String?,
    stage: json['stage'] as String?,
    rematchIndex: json['rematchIndex'] as int?,
    rules: List.unmodifiable(jsonObjects(json['rules'])),
    activity: json['activity'] == null ? null : jsonObject(json['activity']),
    selectionTrainerIds: randomSelection(json['selection']),
  );

  /// Requirements that must all hold.
  final List<Requirement> requirements;

  /// Whether other requirements exist that the exporter could not decode. An
  /// empty [requirements] list then does not mean free access.
  final bool requirementsIncomplete;

  /// What the player pays in this case.
  final List<Cost> costs;

  /// Number of items received, when it is not one.
  final int? quantity;

  /// Whether the Pokémon received is shiny, when it is fixed.
  final bool? shiny;

  /// The fixed details of the Pokémon received (moves, nature, IVs), when
  /// they differ from the acquisition.
  final JsonMap? pokemon;

  /// Opponents of a battle.
  final List<int> opponentTrainerIds;

  /// Partner of a multi battle.
  final int? partnerTrainerId;

  /// Battle format, such as `single` or `double`.
  final String? format;

  /// Battle stage: `initial` or `rematch`.
  final String? stage;

  /// Rematch number of a battle, 0 for the first fight.
  final int? rematchIndex;

  /// Special battle rules, such as a field effect.
  final List<JsonMap> rules;

  /// Paid activity of a battle, such as EV training.
  final JsonMap? activity;

  /// Trainers the opponent is picked from at random, or empty when the
  /// opponent is fixed.
  final List<int> selectionTrainerIds;

  /// Whether this alternative and [other] are equal apart from their
  /// requirements: they give or fight the same thing.
  bool sameOutcome(Alternative other) =>
      requirementsIncomplete == other.requirementsIncomplete &&
      quantity == other.quantity &&
      shiny == other.shiny &&
      partnerTrainerId == other.partnerTrainerId &&
      format == other.format &&
      stage == other.stage &&
      rematchIndex == other.rematchIndex &&
      _jsonEquals(costs, other.costs) &&
      _jsonEquals(opponentTrainerIds, other.opponentTrainerIds) &&
      _jsonEquals(pokemon, other.pokemon) &&
      _jsonEquals(rules, other.rules) &&
      _jsonEquals(activity, other.activity) &&
      _jsonEquals(selectionTrainerIds, other.selectionTrainerIds);

  /// Returns a copy with [requirements] instead.
  Alternative withRequirements(List<Requirement> requirements) => Alternative(
    requirements: requirements,
    requirementsIncomplete: requirementsIncomplete,
    costs: costs,
    quantity: quantity,
    shiny: shiny,
    pokemon: pokemon,
    opponentTrainerIds: opponentTrainerIds,
    partnerTrainerId: partnerTrainerId,
    format: format,
    stage: stage,
    rematchIndex: rematchIndex,
    rules: rules,
    activity: activity,
    selectionTrainerIds: selectionTrainerIds,
  );
}

/// Whether [a] and [b] are equal JSON values, compared deeply.
bool _jsonEquals(Object? a, Object? b) => switch ((a, b)) {
  (final List<Object?> a, final List<Object?> b) =>
    a.length == b.length &&
        Iterable<int>.generate(a.length).every((i) => _jsonEquals(a[i], b[i])),
  (final Map<Object?, Object?> a, final Map<Object?, Object?> b) =>
    a.length == b.length &&
        a.keys.every(
          (key) => b.containsKey(key) && _jsonEquals(a[key], b[key]),
        ),
  _ => a == b,
};

/// A comparison of a requirement, such as "at least".
enum Comparison {
  /// Less than.
  lt,

  /// At most.
  le,

  /// Exactly.
  eq,

  /// Not equal.
  ne,

  /// More than.
  gt,

  /// At least.
  ge;

  /// Reads the `operator` of a requirement.
  static Comparison fromJson(Object? json) =>
      values.where((value) => value.name == json).firstOrNull ??
      (throw FormatException('Unknown comparison: $json'));

  /// The comparison that holds exactly when this one does not.
  Comparison get opposite => switch (this) {
    lt => ge,
    le => gt,
    eq => ne,
    ne => eq,
    gt => le,
    ge => lt,
  };
}

/// What the player pays for an alternative.
sealed class Cost {
  const Cost();

  /// Reads a cost of an alternative.
  factory Cost.fromJson(JsonMap json) => switch (json) {
    {'amount': final int amount, 'currency': final String currency} =>
      MoneyCost(amount, currency),
    {'itemId': final int itemId, 'quantity': final int quantity} => ItemCost(
      itemId,
      quantity,
    ),
    _ => throw FormatException('Unknown cost: $json'),
  };
}

/// An amount of money, Pokédollars or BP: a cost or a price.
final class MoneyCost extends Cost {
  /// Creates the cost.
  const MoneyCost(this.amount, this.currency);

  @override
  bool operator ==(Object other) =>
      other is MoneyCost &&
      other.amount == amount &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(amount, currency);

  /// The amount.
  final int amount;

  /// `Pokedollar` or `BP`.
  final String currency;

  /// The amount as shown to the player: `$1,200` for Poké Dollars,
  /// `1,200 BP` otherwise.
  String get text => currency == 'Pokedollar'
      ? '\$${formatAmount(amount)}'
      : '${formatAmount(amount)} $currency';
}

/// Formats [amount] with comma thousands separators, such as `12,500`.
String formatAmount(int amount) =>
    '$amount'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// Items given up.
final class ItemCost extends Cost {
  /// Creates the cost.
  const ItemCost(this.itemId, this.quantity);

  @override
  bool operator ==(Object other) =>
      other is ItemCost && other.itemId == itemId && other.quantity == quantity;

  @override
  int get hashCode => Object.hash(itemId, quantity);

  /// The item.
  final int itemId;

  /// How many.
  final int quantity;
}

/// A requirement of an [Alternative].
///
/// Two requirements are equal when they have the same kind and fields.
sealed class Requirement {
  const Requirement();

  /// Reads a requirement.
  ///
  /// Throws a [FormatException] for an unknown kind: the exporter and the app
  /// share the list of kinds.
  factory Requirement.fromJson(JsonMap json) => switch (json['kind']) {
    'milestone' => MilestoneRequirement(
      json['milestoneId'] as String,
      completed: json['completed'] as bool,
    ),
    'setting' => SettingRequirement(
      json['setting'] as String,
      enabled: json['enabled'] as bool,
      challenge: json['challenge'] as String?,
    ),
    'trainerDefeated' => TrainerDefeatedRequirement(json['trainerId'] as int),
    'itemQuantity' => ItemQuantityRequirement(
      json['itemId'] as int,
      Comparison.fromJson(json['operator']),
      json['quantity'] as int,
    ),
    'currencyBalance' => CurrencyBalanceRequirement(
      json['currency'] as String,
      Comparison.fromJson(json['operator']),
      json['value'] as int,
    ),
    'level' => LevelRequirement(
      Comparison.fromJson(json['operator']),
      json['value'] as int,
    ),
    'friendship' => const FriendshipRequirement(),
    'timeOfDay' => TimeOfDayRequirement(json['value'] as String),
    'gender' => GenderRequirement(json['value'] as String),
    'weather' => WeatherRequirement(json['value'] as String),
    'nature' => NatureRequirement(
      List.unmodifiable(jsonInts(json['natureIds'])),
    ),
    'knownMove' => KnownMoveRequirement(json['moveId'] as int),
    'knownMoveType' => KnownMoveTypeRequirement(json['typeId'] as int),
    'partySpecies' => PartySpeciesRequirement(json['speciesId'] as int),
    'personalityGroup' => PersonalityGroupRequirement(json['group'] as int),
    'statComparison' => StatComparisonRequirement(
      _stat(json['left']),
      Comparison.fromJson(json['operator']),
      _stat(json['right']),
    ),
    'pokemonStat' => PokemonStatRequirement(
      _stat(json['stat']),
      json['category'] as String,
      Comparison.fromJson(json['operator']),
      json['value'] as int,
    ),
    'shinyPokemon' => ShinyPokemonRequirement(shiny: json['shiny'] as bool),
    'partyType' => PartyTypeRequirement(
      json['typeId'] as int,
      present: json['present'] as bool,
      includesMegaEvolutions: json['includesMegaEvolutions'] == true,
    ),
    'followerType' => FollowerTypeRequirement(json['typeId'] as int),
    'starterType' => StarterTypeRequirement(
      List.unmodifiable(jsonInts(json['typeIds'])),
    ),
    'starterRegion' => StarterRegionRequirement(json['region'] as String),
    'storyPhase' => StoryPhaseRequirement(
      json['storyId'] as String,
      json['phase'] as String,
    ),
    'fossilChoice' => FossilChoiceRequirement(
      json['fossil'] as String,
      chosen: json['chosen'] as bool,
    ),
    'consecutiveWins' => ConsecutiveWinsRequirement(
      json['activity'] as String,
      Comparison.fromJson(json['operator']),
      json['value'] as int,
    ),
    'simulatorMode' => SimulatorModeRequirement(json['mode'] as String),
    'freeRoamingSlot' => const FreeRoamingSlotRequirement(),
    'freePartySlot' => const FreePartySlotRequirement(),
    final kind => throw FormatException('Unknown requirement: $kind'),
  };

  static Stat _stat(Object? key) =>
      Stat.byKey(key) ?? (throw FormatException('Unknown stat: $key'));

  /// The kind and fields, compared by [==].
  Object get _fields;

  @override
  bool operator ==(Object other) =>
      other is Requirement &&
      other.runtimeType == runtimeType &&
      other._fields == _fields;

  @override
  int get hashCode => Object.hash(runtimeType, _fields);

  /// The kind and fields, such as `MilestoneRequirement(milestone:Brock,
  /// true)`. Stable, so it can identify the requirement in a signature.
  @override
  String toString() => '$runtimeType$_fields';
}

/// A story milestone, such as a badge, is done or not yet done.
final class MilestoneRequirement extends Requirement {
  /// Creates the requirement.
  const MilestoneRequirement(this.milestoneId, {required this.completed});

  /// The milestone, such as `milestone:Brock`.
  final String milestoneId;

  /// Whether the milestone must be done, rather than not yet done.
  final bool completed;

  @override
  Object get _fields => (milestoneId, completed);
}

/// A game setting, such as Hardcore mode, is on or off.
final class SettingRequirement extends Requirement {
  /// Creates the requirement.
  const SettingRequirement(
    this.setting, {
    required this.enabled,
    this.challenge,
  });

  /// The setting, such as `hardcore` or `minimalGrinding`.
  final String setting;

  /// Whether the setting must be on.
  final bool enabled;

  /// The challenge the setting belongs to, such as `puzzle`.
  final String? challenge;

  @override
  Object get _fields => (setting, enabled, challenge);
}

/// A trainer was defeated.
final class TrainerDefeatedRequirement extends Requirement {
  /// Creates the requirement.
  const TrainerDefeatedRequirement(this.trainerId);

  /// The trainer.
  final int trainerId;

  @override
  Object get _fields => trainerId;
}

/// The player has a number of an item.
final class ItemQuantityRequirement extends Requirement {
  /// Creates the requirement.
  const ItemQuantityRequirement(this.itemId, this.comparison, this.quantity);

  /// The item.
  final int itemId;

  /// How [quantity] is compared.
  final Comparison comparison;

  /// The number compared with.
  final int quantity;

  @override
  Object get _fields => (itemId, comparison, quantity);
}

/// The player has an amount of money.
final class CurrencyBalanceRequirement extends Requirement {
  /// Creates the requirement.
  const CurrencyBalanceRequirement(this.currency, this.comparison, this.value);

  /// `Pokedollar` or `BP`.
  final String currency;

  /// How [value] is compared.
  final Comparison comparison;

  /// The amount compared with.
  final int value;

  @override
  Object get _fields => (currency, comparison, value);
}

/// The Pokémon reaches a level, for evolutions.
final class LevelRequirement extends Requirement {
  /// Creates the requirement.
  const LevelRequirement(this.comparison, this.value);

  /// How [value] is compared.
  final Comparison comparison;

  /// The level.
  final int value;

  @override
  Object get _fields => (comparison, value);
}

/// The Pokémon has high friendship, for evolutions.
final class FriendshipRequirement extends Requirement {
  /// Creates the requirement.
  const FriendshipRequirement();

  @override
  Object get _fields => const ();
}

/// A time of day, such as `night`, for evolutions.
final class TimeOfDayRequirement extends Requirement {
  /// Creates the requirement.
  const TimeOfDayRequirement(this.value);

  /// `day`, `dusk` or `night`.
  final String value;

  @override
  Object get _fields => value;
}

/// The Pokémon has a gender, for evolutions.
final class GenderRequirement extends Requirement {
  /// Creates the requirement.
  const GenderRequirement(this.value);

  /// `male` or `female`.
  final String value;

  @override
  Object get _fields => value;
}

/// The weather, such as `rain`, for evolutions.
final class WeatherRequirement extends Requirement {
  /// Creates the requirement.
  const WeatherRequirement(this.value);

  /// The weather.
  final String value;

  @override
  Object get _fields => value;
}

/// The Pokémon has one of some natures, for evolutions.
final class NatureRequirement extends Requirement {
  /// Creates the requirement.
  const NatureRequirement(this.natureIds);

  /// The natures.
  final List<int> natureIds;

  @override
  Object get _fields => natureIds.join(',');
}

/// The Pokémon knows a move, for evolutions.
final class KnownMoveRequirement extends Requirement {
  /// Creates the requirement.
  const KnownMoveRequirement(this.moveId);

  /// The move.
  final int moveId;

  @override
  Object get _fields => moveId;
}

/// The Pokémon knows a move of a type, for evolutions.
final class KnownMoveTypeRequirement extends Requirement {
  /// Creates the requirement.
  const KnownMoveTypeRequirement(this.typeId);

  /// The type.
  final int typeId;

  @override
  Object get _fields => typeId;
}

/// A species is in the party, for evolutions.
final class PartySpeciesRequirement extends Requirement {
  /// Creates the requirement.
  const PartySpeciesRequirement(this.speciesId);

  /// The species.
  final int speciesId;

  @override
  Object get _fields => speciesId;
}

/// The personality value of the Pokémon falls in a group, for evolutions
/// that split at random.
final class PersonalityGroupRequirement extends Requirement {
  /// Creates the requirement.
  const PersonalityGroupRequirement(this.group);

  /// The group, 0 or 1.
  final int group;

  @override
  Object get _fields => group;
}

/// Two stats of the Pokémon compare, for evolutions.
final class StatComparisonRequirement extends Requirement {
  /// Creates the requirement.
  const StatComparisonRequirement(this.left, this.comparison, this.right);

  /// The stats compared.
  final Stat left, right;

  /// How they compare.
  final Comparison comparison;

  @override
  Object get _fields => (left, comparison, right);
}

/// The player shows a Pokémon with a stat value, such as 31 IVs.
final class PokemonStatRequirement extends Requirement {
  /// Creates the requirement.
  const PokemonStatRequirement(
    this.stat,
    this.category,
    this.comparison,
    this.value,
  );

  /// The stat.
  final Stat stat;

  /// `IV`, `EV` or `baseStat`.
  final String category;

  /// How [value] is compared.
  final Comparison comparison;

  /// The value compared with.
  final int value;

  @override
  Object get _fields => (stat, category, comparison, value);
}

/// The player shows a shiny Pokémon.
final class ShinyPokemonRequirement extends Requirement {
  /// Creates the requirement.
  const ShinyPokemonRequirement({required this.shiny});

  /// Whether the Pokémon must be shiny.
  final bool shiny;

  @override
  Object get _fields => shiny;
}

/// A Pokémon of a type is, or is not, in the party.
final class PartyTypeRequirement extends Requirement {
  /// Creates the requirement.
  const PartyTypeRequirement(
    this.typeId, {
    required this.present,
    this.includesMegaEvolutions = false,
  });

  /// The type.
  final int typeId;

  /// Whether such a Pokémon must be present, rather than absent.
  final bool present;

  /// Whether Mega Evolutions count.
  final bool includesMegaEvolutions;

  @override
  Object get _fields => (typeId, present, includesMegaEvolutions);
}

/// The follower Pokémon has a type.
final class FollowerTypeRequirement extends Requirement {
  /// Creates the requirement.
  const FollowerTypeRequirement(this.typeId);

  /// The type.
  final int typeId;

  @override
  Object get _fields => typeId;
}

/// The starter chosen has one of some types.
final class StarterTypeRequirement extends Requirement {
  /// Creates the requirement.
  const StarterTypeRequirement(this.typeIds);

  /// The types.
  final List<int> typeIds;

  @override
  Object get _fields => typeIds.join(',');
}

/// The starter chosen comes from a region.
final class StarterRegionRequirement extends Requirement {
  /// Creates the requirement.
  const StarterRegionRequirement(this.region);

  /// The region, such as `Johto`.
  final String region;

  @override
  Object get _fields => region;
}

/// A scripted story is at a phase, such as the second rival encounter.
final class StoryPhaseRequirement extends Requirement {
  /// Creates the requirement.
  const StoryPhaseRequirement(this.storyId, this.phase);

  /// The story.
  final String storyId;

  /// The phase.
  final String phase;

  @override
  Object get _fields => (storyId, phase);
}

/// A fossil was, or was not, chosen.
final class FossilChoiceRequirement extends Requirement {
  /// Creates the requirement.
  const FossilChoiceRequirement(this.fossil, {required this.chosen});

  /// `dome` or `helix`.
  final String fossil;

  /// Whether it was chosen.
  final bool chosen;

  @override
  Object get _fields => (fossil, chosen);
}

/// A win streak in an activity, such as the Battle Simulator.
final class ConsecutiveWinsRequirement extends Requirement {
  /// Creates the requirement.
  const ConsecutiveWinsRequirement(this.activity, this.comparison, this.value);

  /// The activity.
  final String activity;

  /// How [value] is compared.
  final Comparison comparison;

  /// The number of wins.
  final int value;

  @override
  Object get _fields => (activity, comparison, value);
}

/// The Battle Simulator runs in a mode.
final class SimulatorModeRequirement extends Requirement {
  /// Creates the requirement.
  const SimulatorModeRequirement(this.mode);

  /// `normal` or `hardcore`.
  final String mode;

  @override
  Object get _fields => mode;
}

/// A roaming Pokémon slot is free.
final class FreeRoamingSlotRequirement extends Requirement {
  /// Creates the requirement.
  const FreeRoamingSlotRequirement();

  @override
  Object get _fields => const ();
}

/// A party slot is free.
final class FreePartySlotRequirement extends Requirement {
  /// Creates the requirement.
  const FreePartySlotRequirement();

  @override
  Object get _fields => const ();
}
