import 'package:flutter/foundation.dart';
import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/randomizer.dart';

/// An item a raid boss can drop.
class RaidLoot {
  /// Creates a raid drop.
  const RaidLoot(this.item, this.probability);

  /// The item.
  final DexItems item;

  /// Drop probability, in percent.
  final int probability;
}

/// A raid boss and its drops.
class RaidBoss {
  /// Creates a raid boss.
  const RaidBoss(this.species, this.loot);

  /// The boss species.
  final DexSpecies species;

  /// The possible drops, in catalog order.
  final List<RaidLoot> loot;
}

/// A raid den of one star level in an area.
class RaidDen {
  /// Creates a raid den.
  const RaidDen({
    required this.areaId,
    required this.areaName,
    required this.stars,
    required this.bosses,
    required this.levelRange,
    required this.requirement,
  });

  /// ID of the area of the den.
  final String areaId;

  /// Name of the area of the den.
  final String areaName;

  /// Star level of the den, starting at 1.
  final int stars;

  /// The possible bosses.
  final List<RaidBoss> bosses;

  /// Boss level range `(min, max)` of the den, both included.
  final (int, int) levelRange;

  /// Badges needed for the den to show this star level, such as
  /// "2–4 Gym Badges".
  final String requirement;
}

/// Consecutive star levels of one area that share the same bosses and drops,
/// shown as one entry.
class RaidBand {
  /// Creates a band from consecutive dens.
  const RaidBand(this.tiers);

  /// The dens of the band, by increasing star level.
  final List<RaidDen> tiers;

  /// The lowest star level of the band.
  int get minStars => tiers.first.stars;

  /// The highest star level of the band.
  int get maxStars => tiers.last.stars;

  /// The bosses shared by every den of the band.
  List<RaidBoss> get bosses => tiers.first.bosses;

  /// Whether [stars] is within the band.
  bool contains(int stars) => stars >= minStars && stars <= maxStars;
}

/// Every raid den of the catalog.
class RaidCatalog {
  static const _view = ViewKey<RaidCatalog>('raids');

  RaidCatalog._(DexData data, SaveRandomizer? randomizer) {
    final source = data.source;
    final order = {
      for (final (index, id) in source.areaOrder.indexed) id: index,
    };
    final dens = <RaidDen>[];
    for (final row in source.raids) {
      final areaId = row.areaId;
      final areaName = source.areas[areaId]?['name'] as String?;
      final stars = row.stars;
      final tier = source.raidTiers[stars];
      if (areaName == null || tier == null) continue;
      dens.add(
        RaidDen(
          areaId: areaId,
          areaName: areaName,
          stars: stars,
          levelRange: (tier['minLevel'] as int, tier['maxLevel'] as int),
          requirement: _requirement(tier, source.hallOfFameBadges),
          bosses: [
            for (final boss in row.pokemon)
              if (data.species[_species(boss.speciesId, randomizer)]
                  case final species?)
                RaidBoss(species, [
                  for (final drop in boss.loot)
                    if (data.items[drop.itemId] case final item?)
                      RaidLoot(item, drop.probabilityPercent),
                ]),
          ],
        ),
      );
    }
    dens.sort((a, b) {
      final stars = a.stars.compareTo(b.stars);
      if (stars != 0) return stars;
      return (order[a.areaId] ?? order.length).compareTo(
        order[b.areaId] ?? order.length,
      );
    });
    entries = List.unmodifiable(dens);
  }

  /// The boss species [id], after the species randomizer of the imported
  /// save: raid bosses are created like any Pokémon.
  static int? _species(Object? id, SaveRandomizer? randomizer) =>
      id is int ? randomizer?.speciesId(id) ?? id : null;

  static String _requirement(JsonMap tier, int hallOfFame) {
    final min = tier['minBadges'] as int, max = tier['maxBadges'] as int;
    if (min >= hallOfFame) return 'After Entering the Hall of Fame';
    if (max >= hallOfFame) return '$min or more Gym Badges';
    if (min == max) return '$min Gym Badge${min == 1 ? '' : 's'}';
    return '$min–$max Gym Badges';
  }

  /// Returns the cached raid catalog of [data], building it on first use.
  factory RaidCatalog.fromData(DexData data) {
    final randomizer = SaveRandomizer.current(data);
    return data.views.of(
      _view,
      () => RaidCatalog._(data, randomizer),
      randomizer?.signature,
    );
  }

  /// Every den, in catalog order.
  late final List<RaidDen> entries;

  /// Returns the dens of [areaId], one per star level.
  List<RaidDen> variantsFor(String areaId) =>
      entries.where((den) => den.areaId == areaId).toList(growable: false);

  /// Returns the dens of [areaId] grouped into bands of consecutive star levels
  /// with the same bosses.
  List<RaidBand> bandsFor(String areaId) {
    final groups = <List<RaidDen>>[];
    for (final den in variantsFor(areaId)) {
      final previous = groups.lastOrNull?.last;
      if (previous != null &&
          den.stars == previous.stars + 1 &&
          _hasSameTable(previous, den)) {
        groups.last.add(den);
      } else {
        groups.add([den]);
      }
    }
    return [for (final group in groups) RaidBand(List.unmodifiable(group))];
  }

  static bool _hasSameTable(RaidDen a, RaidDen b) {
    if (a.bosses.length != b.bosses.length) return false;
    for (final (index, boss) in a.bosses.indexed) {
      final other = b.bosses[index];
      if (boss.species.id != other.species.id ||
          !listEquals(
            [for (final slot in boss.loot) (slot.item.id, slot.probability)],
            [for (final slot in other.loot) (slot.item.id, slot.probability)],
          )) {
        return false;
      }
    }
    return true;
  }

  /// Returns the dens whose area or boss name contains [search],
  /// case-insensitive. An empty search returns every den.
  Iterable<RaidDen> search(String? search) {
    final query = search?.trim().toLowerCase() ?? '';
    if (query.isEmpty) return entries;
    return entries.where(
      (den) =>
          den.areaName.toLowerCase().contains(query) ||
          den.bosses.any(
            (boss) => boss.species.name.toLowerCase().contains(query),
          ),
    );
  }
}
