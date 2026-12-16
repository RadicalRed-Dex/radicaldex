import 'package:radicaldex/models/dex_pokemons.dart';

/// A class representing a trainer
class DexTrainers {
  /// Creates a trainer.
  DexTrainers({
    required this.id,
    required this.name,
    required this.cap,
    required this.hardcoreTeam,
    required this.normalTeam,
    required this.areaName,
    this.teamVariants = const [],
  });

  /// The ID of the trainer
  final int id;

  /// The name of the trainer
  final String name;

  /// The trainer's Pokémon list in hardcore mode
  final List<DexPokemons> hardcoreTeam;

  /// The trainer's Pokémon list in normal mode
  final List<DexPokemons> normalTeam;

  /// The level cap before this trainer becomes available.
  final int cap;

  /// The name of the area where the trainer is located.
  final String areaName;

  /// Every team of the trainer with its conditions. [normalTeam] and
  /// [hardcoreTeam] are the default team of each mode, taken from these.
  final List<Map<String, dynamic>> teamVariants;
}
