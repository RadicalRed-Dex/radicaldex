/// The six Pokémon stats, in ROM order, with their catalog key and labels.
enum Stat {
  /// Hit points.
  hp('hp', 'HP', 'HP', 'HP'),

  /// Attack.
  attack('attack', 'Attack', 'Atk', 'Attack'),

  /// Defense.
  defense('defense', 'Defense', 'Def', 'Defense'),

  /// Speed.
  speed('speed', 'Speed', 'Spe', 'Speed'),

  /// Special Attack.
  specialAttack('specialAttack', 'Sp. Atk', 'SpA', 'Special Attack'),

  /// Special Defense.
  specialDefense('specialDefense', 'Sp. Def', 'SpD', 'Special Defense');

  const Stat(this.key, this.label, this.shortLabel, this.longLabel);

  /// Name of the stat in data.json, such as `specialAttack`.
  final String key;

  /// Label used in lists and sentences, such as "Sp. Atk".
  final String label;

  /// Three-letter label used in compact grids, such as "SpA".
  final String shortLabel;

  /// Label written out in full, such as "Special Attack".
  final String longLabel;

  /// The stats in the order the game shows them: HP, Attack, Defense,
  /// Sp. Atk, Sp. Def, Speed.
  static const displayOrder = [
    hp,
    attack,
    defense,
    specialAttack,
    specialDefense,
    speed,
  ];

  /// The stat named [key] in data.json, or `null`.
  static Stat? byKey(Object? key) {
    for (final stat in values) {
      if (stat.key == key) return stat;
    }
    return null;
  }

  /// The value of this stat at [level] for a [base] stat, an [iv] and an
  /// [ev], with the nature multiplier in tenths ([natureTenths]: 9, 10 or 11).
  ///
  /// Uses the integer formula of the games. The nature does not change HP.
  int valueAt({
    required int base,
    required int level,
    int iv = 0,
    int ev = 0,
    int natureTenths = 10,
  }) {
    final core = (2 * base + iv + ev ~/ 4) * level ~/ 100;
    if (this == hp) return core + level + 10;
    return (core + 5) * natureTenths ~/ 10;
  }
}

/// Stat keys used by the catalog, in ROM order.
final List<String> statNames = List.unmodifiable([
  for (final stat in Stat.values) stat.key,
]);
