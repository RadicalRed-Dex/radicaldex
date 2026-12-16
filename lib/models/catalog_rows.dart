import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/catalog_source.dart';

/// A trainer battle of data.json `battles`.
class Battle {
  Battle._({
    required this.id,
    required this.areaId,
    required this.trainerId,
    required this.availability,
    required this.selectionTrainerIds,
    required this.nextBattleId,
    required this.activity,
    required this.scripted,
    required this.catchable,
  });

  /// Reads a row of `battles`.
  factory Battle.fromJson(JsonMap json) {
    final kind = json['kind'];
    if (kind != null && kind != 'scripted') {
      throw FormatException('Unknown battle kind in ${json['id']}');
    }
    return Battle._(
      id: json['id'] as String,
      areaId: json['areaId'] as String,
      trainerId: json['trainerId'] as int,
      availability: Availability.fromJson(json['availability']),
      selectionTrainerIds: randomSelection(json['selection']),
      nextBattleId: json['nextBattleId'] as String?,
      activity: json['activity'] == null ? null : jsonObject(json['activity']),
      scripted: kind == 'scripted',
      catchable: json['catchable'] == true,
    );
  }

  /// Unique ID, such as `battle:33b4e9dd508d`.
  final String id;

  /// The area where the battle takes place.
  final String areaId;

  /// The trainer fought.
  final int trainerId;

  /// When the battle happens, and against whom.
  final Availability availability;

  /// Trainers the opponent is picked from at random, or empty when the
  /// opponent is fixed.
  final List<int> selectionTrainerIds;

  /// The battle that follows this one in the same area, such as the next
  /// round of a tournament.
  final String? nextBattleId;

  /// Activity attached to the battle, such as a puzzle or Metronome gambling.
  final JsonMap? activity;

  /// Whether the battle is scripted, such as a story battle the player
  /// cannot lose.
  final bool scripted;

  /// Whether the opponent's Pokémon can be caught.
  final bool catchable;
}

/// What an acquisition gives.
enum AcquisitionKind {
  /// A Pokémon.
  pokemon,

  /// An item.
  item,

  /// A move taught by a tutor.
  move,

  /// Money or points, such as Battle Points.
  currency;

  static AcquisitionKind _fromJson(Object? json) => switch (json) {
    'pokemon' => pokemon,
    'item' => item,
    'move' => move,
    'currency' => currency,
    _ => throw FormatException('Unknown acquisition kind: $json'),
  };
}

/// A way to obtain a Pokémon, an item, a move or currency, from data.json
/// `acquisitions`.
///
/// Nested records the app reads only in one place (`trade`, `pokemon`,
/// `evsByMode`, `moveReminderLimit`) stay JSON objects.
class Acquisition {
  Acquisition._(JsonMap json)
    : id = json['id'] as String,
      kind = AcquisitionKind._fromJson(json['kind']),
      method = json['method'] as String,
      areaIds = List.unmodifiable(jsonStrings(json['areaIds'])),
      availability = Availability.fromJson(json['availability']),
      itemId = json['itemId'] as int?,
      quantity = json['quantity'] as int?,
      currency = json['currency'] as String?,
      price = json['price'] as int?,
      speciesId = json['speciesId'] as int?,
      level = json['level'] as int?,
      levelRule = json['levelRule'] as String?,
      heldItemId = json['heldItemId'] as int?,
      code = json['code'] as String?,
      speciesSelection = json['speciesSelection'] as String?,
      possibleSpeciesIds = List.unmodifiable(
        jsonInts(json['possibleSpeciesIds']),
      ),
      moveId = json['moveId'] as int?,
      exclusiveMoveIds = List.unmodifiable(jsonInts(json['exclusiveMoveIds'])),
      npcSpriteId = json['npcSpriteId'] as String?,
      repeatable = json['repeatable'] == true,
      choiceGroup = json['choiceGroup'] as String?,
      maximumChoices = json['maximumChoices'] as int?,
      storage = json['storage'] as String?,
      abilitySelection = json['abilitySelection'] as String?,
      abilityChoices = List.unmodifiable(jsonStrings(json['abilityChoices'])),
      abilityId = json['abilityId'] as int?,
      unlockAreaIds = List.unmodifiable(jsonStrings(json['unlockAreaIds'])),
      roamingRegion = json['roamingRegion'] as String?,
      encounterMethods = List.unmodifiable(
        jsonStrings(json['encounterMethods']),
      ),
      copies = json['copies'] as int?,
      requestedSpeciesId = json['requestedSpeciesId'] as int?,
      shiny = json['shiny'] == true,
      trade = _objectOrNull(json['trade']),
      pokemon = _objectOrNull(json['pokemon']),
      evsByMode = _objectOrNull(json['evsByMode']),
      moveReminderLimit = _objectOrNull(json['moveReminderLimit']);

  /// Reads a row of `acquisitions`.
  factory Acquisition.fromJson(JsonMap json) => Acquisition._(json);

  /// Unique ID, a content hash.
  final String id;

  /// What is obtained.
  final AcquisitionKind kind;

  /// How it is obtained, such as `shop`, `gift`, `hidden` or `tutor`.
  final String method;

  /// Areas where it is obtained, possibly none.
  final List<String> areaIds;

  /// When it can be obtained, and what it costs then.
  final Availability availability;

  /// The item given, for items, or the item that pays a tutor.
  final int? itemId;

  /// Number of items given, when fixed.
  final int? quantity;

  /// Currency of [price], such as `Pokedollar` or `BP`.
  final String? currency;

  /// Price in [currency].
  final int? price;

  /// The species given, for Pokémon.
  final int? speciesId;

  /// Fixed level of the Pokémon.
  final int? level;

  /// How the level is chosen when it is not fixed, such as
  /// `sameAsOfferedPokemon`.
  final String? levelRule;

  /// Item held by the Pokémon.
  final int? heldItemId;

  /// The Mystery Gift code that gives it.
  final String? code;

  /// How the species is chosen when there is no [speciesId], such as
  /// `choice` or `generated`.
  final String? speciesSelection;

  /// Species a reward without [speciesId] can give, when the exporter could
  /// list them.
  final List<int> possibleSpeciesIds;

  /// The move taught, for tutors.
  final int? moveId;

  /// Moves that only this tutor teaches.
  final List<int> exclusiveMoveIds;

  /// Sprite of the tutor or the NPC that gives it.
  final String? npcSpriteId;

  /// Whether it can be obtained more than once.
  final bool repeatable;

  /// Group of mutually exclusive choices this acquisition belongs to.
  final String? choiceGroup;

  /// Number of choices of [choiceGroup] the player can take.
  final int? maximumChoices;

  /// Where a received item goes, such as `bag`.
  final String? storage;

  /// How the ability is chosen, such as `normalFirst` or `choice`.
  final String? abilitySelection;

  /// Ability slots the player picks from when [abilitySelection] is `choice`.
  final List<String> abilityChoices;

  /// Fixed ability of the Pokémon.
  final int? abilityId;

  /// Areas whose progress unlocks it, such as the Battle Simulator.
  final List<String> unlockAreaIds;

  /// Region where a roaming Pokémon moves.
  final String? roamingRegion;

  /// Encounter methods of a roaming Pokémon.
  final List<String> encounterMethods;

  /// Number of copies given at once.
  final int? copies;

  /// Species the player gives in a trade.
  final int? requestedSpeciesId;

  /// Whether the Pokémon is always shiny.
  final bool shiny;

  /// Details of an in-game trade: nickname, original trainer, IVs, nature.
  final JsonMap? trade;

  /// Fixed details of the Pokémon given: moves, nature, IVs.
  final JsonMap? pokemon;

  /// EVs of the Pokémon given, by difficulty mode.
  final JsonMap? evsByMode;

  /// Move Reminder uses given with the Pokémon, by move name.
  final JsonMap? moveReminderLimit;

  static JsonMap? _objectOrNull(Object? json) =>
      json == null ? null : jsonObject(json);
}

/// A wild encounter table of data.json `encounters`.
class Encounter {
  Encounter._({
    required this.id,
    required this.areaId,
    required this.method,
    required this.timeOfDay,
    required this.slots,
  });

  /// Reads a row of `encounters`.
  factory Encounter.fromJson(JsonMap json) => Encounter._(
    id: json['id'] as String,
    areaId: json['areaId'] as String,
    method: json['method'] as String,
    timeOfDay: json['timeOfDay'] as String?,
    slots: List.unmodifiable(
      jsonObjects(json['slots']).map(
        (slot) => EncounterSlot(
          speciesId: slot['speciesId'] as int,
          minLevel: slot['minLevel'] as int,
          maxLevel: slot['maxLevel'] as int,
          probabilityPercent: slot['probabilityPercent'] as int?,
        ),
      ),
    ),
  );

  /// Unique ID.
  final String id;

  /// The area of the table.
  final String areaId;

  /// How the Pokémon are met, such as `grass`, `surf` or `oldRod`.
  final String method;

  /// Time of day of the table, such as `day`, or `null` for any time.
  final String? timeOfDay;

  /// The slots, in game order. The same species can fill several slots.
  final List<EncounterSlot> slots;
}

/// One slot of an [Encounter] table.
class EncounterSlot {
  /// Creates a slot.
  const EncounterSlot({
    required this.speciesId,
    required this.minLevel,
    required this.maxLevel,
    this.probabilityPercent,
  });

  /// The species met.
  final int speciesId;

  /// Level range.
  final int minLevel, maxLevel;

  /// Chance of the slot, or `null` when the game uses its default rates.
  final int? probabilityPercent;
}

/// A raid den of data.json `raids`.
class Raid {
  Raid._({
    required this.id,
    required this.areaId,
    required this.stars,
    required this.minimumStageId,
    required this.pokemon,
  });

  /// Reads a row of `raids`.
  factory Raid.fromJson(JsonMap json) => Raid._(
    id: json['id'] as String,
    areaId: json['areaId'] as String,
    stars: json['stars'] as int,
    minimumStageId: json['minimumStageId'] as int? ?? 0,
    pokemon: List.unmodifiable(
      jsonObjects(json['pokemon']).map(
        (pokemon) => RaidPokemon(
          speciesId: pokemon['speciesId'] as int,
          loot: List.unmodifiable(
            jsonObjects(pokemon['loot']).map(
              (loot) => RaidDrop(
                itemId: loot['itemId'] as int,
                probabilityPercent: loot['probabilityPercent'] as int,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// Unique ID.
  final String id;

  /// The area of the den.
  final String areaId;

  /// Star level, which gives the level range in `raidRules.tiers`.
  final int stars;

  /// The progression stage from which the den's area can be reached, 0 when
  /// the exporter gives none.
  final int minimumStageId;

  /// The Pokémon met in the den.
  final List<RaidPokemon> pokemon;
}

/// A Pokémon of a [Raid] den.
class RaidPokemon {
  /// Creates a boss.
  const RaidPokemon({required this.speciesId, required this.loot});

  /// The species.
  final int speciesId;

  /// Items dropped after the raid.
  final List<RaidDrop> loot;
}

/// An item dropped by a [RaidPokemon].
class RaidDrop {
  /// Creates a drop.
  const RaidDrop({required this.itemId, required this.probabilityPercent});

  /// The item.
  final int itemId;

  /// Chance of the drop.
  final int probabilityPercent;
}
