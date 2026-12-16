import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

/// A pool of species that can hatch from a Wonder Egg.
class WonderEggPool {
  /// Creates a Wonder Egg pool.
  const WonderEggPool(this.id, this.label, this.name, this.speciesIds);

  /// Pool key in the catalog, such as `pewter`.
  final String id;

  /// Short label of the pool, such as "Pewter".
  final String label;

  /// Full name of the egg, such as "Pewter Wonder Egg".
  final String name;

  /// IDs of the species that can hatch.
  final Set<int> speciesIds;

  /// Reads the Wonder Egg pools of [data]. Returns an empty list when the
  /// catalog has none.
  static List<WonderEggPool> read(DexData data) {
    final pools = data.source.pokemonPools;
    if (pools == null || pools['egg'] is! Map) return const [];
    final eggs = pools['egg'] as Map;
    final names = pools['eggNames'] is Map
        ? pools['eggNames'] as Map
        : const <Object?, Object?>{};
    // Only the pools with a short label are eggs; the Sevii table has none
    // because it is used by the Seviian reward code.
    final labels = pools['eggLabels'];
    if (labels is! Map) return const [];
    return [
      for (final MapEntry(:key, :value) in labels.entries)
        if (eggs[key] is List && value is String)
          WonderEggPool(
            key as String,
            value,
            names[key] as String? ?? value,
            jsonInts(eggs[key]).toSet(),
          ),
    ];
  }
}
