/// A Pokémon read from a save, in the party or in a box.
///
/// Radical Red stores Pokémon unencrypted. Party records have 100 bytes and
/// keep the level, PP and stats; box records have 58 bytes and pack the four
/// moves in five bytes.
class SavePokemon {
  /// Creates a Pokémon record.
  const SavePokemon({
    required this.personality,
    required this.originalTrainerId,
    required this.nickname,
    required this.originalTrainerName,
    required this.speciesId,
    required this.heldItemId,
    required this.experience,
    required this.friendship,
    required this.moveIds,
    required this.evs,
    required this.ivs,
    required this.isEgg,
    required this.hasHiddenAbility,
    required this.metLocation,
    this.level,
    this.pp,
    this.stats,
  });

  /// The personality value (PID).
  final int personality;

  /// The 32-bit ID of the original trainer: Secret ID << 16 | Trainer ID.
  final int originalTrainerId;

  /// The nickname, or the species name in capitals when none was given.
  final String nickname;

  /// The original trainer's name.
  final String originalTrainerName;

  /// The internal species ID, as in the catalog.
  final int speciesId;

  /// The held item ID, or 0.
  final int heldItemId;

  /// Total experience points.
  final int experience;

  /// Friendship, 0 to 255.
  final int friendship;

  /// The four move IDs; 0 is an empty slot.
  final List<int> moveIds;

  /// Effort values: HP, Attack, Defense, Speed, Sp. Atk, Sp. Def.
  final List<int> evs;

  /// Individual values, in the same order as [evs].
  final List<int> ivs;

  /// Whether this is an egg.
  final bool isEgg;

  /// Whether the Pokémon has its hidden ability (bit 31 of the IV word).
  final bool hasHiddenAbility;

  /// The map section where it was met.
  final int metLocation;

  /// The level. Only party records store it; use [levelFromExperience] for
  /// boxed Pokémon.
  final int? level;

  /// Current PP of each move. Party only.
  final List<int>? pp;

  /// Current HP, max HP, Attack, Defense, Speed, Sp. Atk, Sp. Def. Party
  /// only.
  final List<int>? stats;

  /// The nature ID, from 0 (Hardy) to 24 (Quirky).
  int get natureId => personality % 25;

  /// The ability slot used before any randomizer: 0 for the hidden
  /// ability, otherwise 1 or 2 from the personality value. The caller falls
  /// back to slot 1 when the species has no ability in that slot.
  int get abilitySlot => hasHiddenAbility ? 0 : (personality & 1) + 1;

  /// Whether the Pokémon is shiny: the two halves of the original trainer's
  /// ID XOR the two halves of the personality value give less than 8.
  /// Confirmed on a save with known shinies.
  bool get isShiny =>
      ((originalTrainerId >> 16) ^
          (originalTrainerId & 0xFFFF) ^
          (personality >> 16) ^
          (personality & 0xFFFF)) <
      8;

  /// The level for [experience] on [growthRate], the catalog name of a
  /// growth rate (`mediumFast`, `slow`…). Returns `null` for an unknown
  /// rate.
  static int? levelFromExperience(int experience, String? growthRate) {
    final curve = _curves[growthRate];
    if (curve == null) return null;
    var level = 1;
    while (level < 100 && curve(level + 1) <= experience) {
      level++;
    }
    return level;
  }

  static final Map<String, int Function(int)> _curves = {
    'fast': (n) => 4 * n * n * n ~/ 5,
    'mediumFast': (n) => n * n * n,
    'mediumSlow': (n) =>
        n == 1 ? 0 : 6 * n * n * n ~/ 5 - 15 * n * n + 100 * n - 140,
    'slow': (n) => 5 * n * n * n ~/ 4,
    'erratic': (n) {
      final c = n * n * n;
      if (n <= 50) return c * (100 - n) ~/ 50;
      if (n <= 68) return c * (150 - n) ~/ 100;
      if (n <= 98) return c * ((1911 - 10 * n) ~/ 3) ~/ 500;
      return c * (160 - n) ~/ 100;
    },
    'fluctuating': (n) {
      final c = n * n * n;
      if (n <= 15) return c * ((n + 1) ~/ 3 + 24) ~/ 50;
      if (n <= 36) return c * (n + 14) ~/ 50;
      return c * (n ~/ 2 + 32) ~/ 50;
    },
  };
}

/// One stack of items in a bag pocket.
typedef BagItem = ({int itemId, int quantity});

/// The five bag pockets, in the order of the game.
enum BagPocket {
  /// Items.
  items('Items'),

  /// Key Items.
  keyItems('Key Items'),

  /// Poké Balls.
  pokeBalls('Poké Balls'),

  /// TMs and HMs.
  tmsHms('TMs & HMs'),

  /// Berries.
  berries('Berries');

  const BagPocket(this.label);

  /// The pocket name shown to the user.
  final String label;
}

/// A PC box.
class SaveBox {
  /// Creates a box.
  const SaveBox({required this.name, required this.slots});

  /// The name given in the game.
  final String name;

  /// The 30 slots, left to right then top to bottom; `null` when empty.
  final List<SavePokemon?> slots;

  /// The Pokémon in the box.
  Iterable<SavePokemon> get pokemon => slots.nonNulls;
}

/// The Battle Simulator values of a save: Battle Points and win streaks.
typedef SaveBattleSimulator = ({
  int battlePoints,
  int currentStreak,
  int bestNormalStreak,
  int bestHardcoreStreak,
});

/// A Pokémon of a team in the Hall of Fame.
class HallOfFamePokemon {
  /// Creates a Hall of Fame record.
  const HallOfFamePokemon({
    required this.originalTrainerId,
    required this.personality,
    required this.speciesId,
    required this.level,
    required this.nickname,
  });

  /// Secret ID << 16 | Trainer ID of the original trainer.
  final int originalTrainerId;

  /// The personality value (PID).
  final int personality;

  /// The internal species ID.
  final int speciesId;

  /// The level when the team entered the Hall of Fame.
  final int level;

  /// The nickname, or the species name when none was given.
  final String nickname;

  /// Whether the Pokémon is shiny, with the usual Gen 3 formula.
  bool get isShiny =>
      (originalTrainerId >> 16 ^
          originalTrainerId & 0xFFFF ^
          personality >> 16 ^
          personality & 0xFFFF) <
      8;
}
